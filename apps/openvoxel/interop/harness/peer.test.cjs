'use strict'

const test = require('node:test')
const assert = require('node:assert/strict')
const { catalogue } = require('./peer.cjs')
const { exercise, control, check } = require('./session.cjs')

const rows = catalogue()
const get = id => rows.find(r => r.protocol === id)
const sample = async (id, mode) => {
  const outcome = await exercise(get(id), mode, control, 5000)
  assert.equal(outcome.ok, true, outcome.error)
  return outcome
}

test('catalogue detects aliases, release labels and missing codecs', () => {
  assert.equal(new Set(rows.map(r => r.protocol)).size, rows.length)
  assert.ok(rows.every(r => !r.advertised || !r.unavailable))
  assert.deepEqual(rows.filter(r => r.unavailable).map(r => r.protocol), [4, 485, 776, 777, 778])
  assert.equal(get(108).codecIsRelease, false)
  assert.deepEqual(get(108).releases, ['1.9.1'])
  assert.deepEqual(get(763).releases, ['1.20', '1.20.1'])
  assert.equal(get(5).encoding, 'i32')
  assert.equal(get(338).encoding, 'varint')
  assert.equal(get(340).encoding, 'i64')
  assert.equal(get(763).configuration, false)
  assert.equal(get(764).configuration, true)
})

test('status needs an actual peer ping and matching pong', async () => {
  const { peer, client } = await sample(47, 'status')
  assert.throws(() => check(get(47), 'status', { ...peer, pong: 'other' }, client))
  assert.throws(() => check(get(47), 'status', { ...peer, events: [] }, client))
  assert.throws(() => check(get(47), 'status', peer, { ...client, protocol: 5 }))
})

test('old and new position responses precede the exact keepalive echo', async () => {
  for (const id of [5, 47, 107, 340, 764]) {
    const { peer, client } = await sample(id, 'keepalive')
    const verify = (log, json = client) => check(get(id), 'keepalive', log, json)
    assert.ok(peer.events.includes(id < 107 ? '<position_look' : '<teleport_confirm'))
    assert.ok(BigInt(peer.challenge) > 0n)
    assert.throws(() => verify({ ...peer, echo: 'wrong' }))
    assert.throws(() => verify({ ...peer, events: [...peer.events, '<keep_alive'] }))
    assert.throws(() => verify({ ...peer, positionMatched: false }))
    assert.throws(() => verify({ ...peer, endpointMatched: false }))
    assert.throws(() => verify(peer, { ...client, joined: false }))
    assert.throws(() => verify(peer, { ...client, keepalives: 0 }))
    assert.throws(() => verify(peer, { ...client, entity: 0 }))
    assert.throws(() => verify(peer, { ...client, position: [0, 0, 0] }))
    assert.throws(() => verify(peer, { ...client, compression: 2 }))
  }
})

test('a modern disconnect needs configuration, JOIN, echo and kick in order', async () => {
  const row = get(775)
  const { peer, client } = await sample(row.protocol, 'disconnect')
  const verify = (events, json = client) => check(row, 'disconnect', { ...peer, events }, json)
  assert.ok(BigInt(peer.challenge) < -(2n ** 53n))
  assert.notEqual(String(Number(peer.challenge)), peer.challenge)
  for (const name of ['>compress', '<login_acknowledged', '>registry_data', '<finish_configuration',
    '>login', '<teleport_confirm', '<keep_alive', '>kick_disconnect']) {
    assert.throws(() => verify(peer.events.filter(event => event !== name)))
  }
  assert.throws(() => verify([...peer.events].reverse()))
  assert.throws(() => verify(peer.events, { ...client, disconnected: false }))
})
