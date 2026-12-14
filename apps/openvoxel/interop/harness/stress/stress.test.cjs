'use strict'

const test = require('node:test')
const assert = require('node:assert/strict')
const { plans, validate, summary } = require('./run.cjs')
const { challenge, target } = require('./flow.cjs')
const { rows, prefix } = require('./link.cjs')

test('each available wire ID is exercised once, with supplementary sources labeled', () => {
  const all = rows()
  assert.equal(all.length, 53)
  assert.equal(new Set(all.map(r => r.protocol)).size, 53)
  assert.deepEqual(all.filter(r => r.sha256).map(r => r.protocol), [4, 485, 776, 777, 778])
  assert.equal(all.find(r => r.protocol === 108).codecIsRelease, false)
  assert.equal(all.flatMap(r => plans(r.protocol, 'network')).length, 312)
  assert.equal(all.flatMap(r => plans(r.protocol, 'diagnostics')).length, 47)
  assert.equal(all.flatMap(r => plans(r.protocol, 'soak')).length, 53)
  for (const row of all) {
    const common = plans(row.protocol, 'network').map(p => p.name)
    assert.ok(['soak', 'auth', 'cut-play', 'cut-login', 'split-status'].every(n => common.includes(n)))
    assert.equal(common.includes('encrypted-options'), row.protocol === 778)
    assert.ok(!common.includes('short-join'))
  }
})

test('the write prefix is computed from the final frame length', () => {
  for (const [length, header] of [[1, [1]], [127, [127]], [128, [128, 1]], [16384, [128, 128, 1]]]) {
    assert.deepEqual([...prefix(Buffer.alloc(length)).subarray(0, -length)], header)
  }
})

test('signed endpoints, relative flags and re-entry pose have exact expected values', () => {
  for (const id of [4, 47, 338]) {
    assert.equal(challenge(id, 0), -2147483648)
    assert.equal(challenge(id, 1), 2147483647)
  }
  assert.equal(challenge(340, 0), -(1n << 63n))
  assert.equal(challenge(778, 1), (1n << 63n) - 1n)
  const last = [10, 42, -3, 2, 8]
  assert.equal(target(4, 6, last).params.flags, 0)
  assert.equal(target(47, 6, last).params.flags, 31)
  assert.equal(target(777, 6, last).params.flags.pitch, true)
  assert.deepEqual(target(777, 6, last).pose, [10.25, 42.5, -2.25, 3, 9.25])
  assert.equal(target(778, 49, [0, 0, 0, 0, 0]).pose[0], 0.25)
})

test('timeouts, forbidden replies and malformed-frame success cannot count as passing', () => {
  const find = name => plans(778, 'all').find(p => p.name === name)
  const refusal = {
    code: 1, client: { ok: false, kind: 'PermissionDenied' }, peer: { refusalReplyBytes: 0 }
  }
  validate(refusal, find('auth'))
  assert.throws(() => validate({ ...refusal, peer: { refusalReplyBytes: 1 } }, find('auth')))
  const transfer = { ...refusal, client: { ...refusal.client, error: 'Transfers refused' } }
  validate(transfer, find('play-transfer'))
  assert.throws(() => validate({ ...transfer, client: { ...transfer.client, error: 'Bad data' } }, find('play-transfer')))
  const stall = {
    code: 1, ms: 241, timeout: 240, peer: { writes: 4 }, client: { ok: false, kind: 'TimedOut' }
  }
  validate(stall, find('trickle-status'))
  assert.throws(() => validate({ ...stall, ms: 600 }, find('trickle-status')))
  assert.throws(() => validate({ ...stall, ms: 20 }, find('stall-login')))
  assert.throws(() => validate({ ...stall, peer: { writes: 8 } }, find('trickle-status')))
  for (const name of ['short-join', 'short-kick', 'bad-reason']) {
    assert.throws(() => validate({ code: 0, client: { ok: true } }, find(name)))
  }
  const totals = summary([{ ok: false, mode: 'soak' }])
  assert.equal(totals.successfulSoaks.sessions, 0)
  assert.equal(totals.byCase.soak.failed, 1)
})
