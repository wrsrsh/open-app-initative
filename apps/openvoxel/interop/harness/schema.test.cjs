'use strict'

const test = require('node:test')
const assert = require('node:assert/strict')
const { wrap, unwrap, codecs } = require('./schema-wire.cjs')
const { verify } = require('./audit.cjs')
const sources = require('./schema-sources.json')

test('framing boundaries distinguish a staged threshold from active compression', () => {
  for (const length of [1, 15, 16, 17, 127, 128, 16383, 16384]) {
    const bytes = Buffer.alloc(length, 5)
    const frame = wrap(bytes, 16)
    assert.deepEqual(wrap(bytes, null), bytes)
    assert.deepEqual(unwrap(bytes, null), bytes)
    assert.equal(frame[0] === 0, length < 16)
    assert.deepEqual(unwrap(frame, 16), bytes)
  }
  assert.throws(() => unwrap(Buffer.alloc(17), 16))
  assert.throws(() => unwrap(wrap(Buffer.alloc(17), 16), 18))
  const wrongLength = wrap(Buffer.alloc(18), 16)
  wrongLength[0] = 19
  assert.throws(() => unwrap(wrongLength, 16))
})

test('schema selection is pinned and rejects a mismatch before compiling', () => {
  assert.deepEqual(sources.map(row => row.protocol), [4, 108, 485, 776, 777, 778])
  for (const row of sources) {
    assert.match(row.source, /^https:\/\/raw\.githubusercontent\.com\/[\w-]+\/minecraft-data\/[a-f0-9]{40}\/data\/pc\/[\d.]+\/protocol\.json$/)
    assert.match(row.sha256, /^[a-f0-9]{64}$/)
  }
  // Read this repository's source manifest as a deliberately incorrect file.
  const bad = { ...sources[0], protocol: 'schema-sources' }
  assert.throws(() => codecs(__dirname, bad), /checksum mismatch/)
})


test('pipelined and fragmented frames keep their individual packet boundaries', async () => {
  const { PassThrough } = require('node:stream')
  const { wire } = require('./schema-wire.cjs')
  const socket = new PassThrough()
  const codec = { parsePacketBuffer: (type, bytes) => ({
    metadata: { size: 2 }, data: { name: 'probe', params: bytes.toString('hex') }
  }) }
  const log = { events: [], states: [] }
  const channel = wire(socket, () => codec, log)
  // One TCP read carries two full frames and part of the third.
  socket.write(Buffer.of(2, 1, 2, 2, 3, 4, 2, 5))
  socket.end(Buffer.of(6))
  assert.equal(await channel.read('probe'), '0102')
  assert.equal(await channel.read('probe'), '0304')
  assert.equal(await channel.read('probe'), '0506')
  assert.deepEqual(log.events, ['<probe', '<probe', '<probe'])
})

test('trace must agree with every reported port and use only local IPv4 TCP', () => {
  const report = {
    kind: 'trace-test', host: '127.0.0.1',
    protocols: [{ tests: [{ ok: true, peer: { port: 37141 } }] }]
  }
  const socket = '10 socket(AF_INET, SOCK_STREAM|SOCK_CLOEXEC, IPPROTO_IP) = 1'
  const trace = [
    socket,
    '10 bind(1, {sa_family=AF_INET, sin_port=htons(0), sin_addr=inet_addr("127.0.0.1")}, 16) = 0',
    '10 listen(1, 511) = 0',
    socket,
    '11 connect(1, {sa_family=AF_INET, sin_port=htons(37141), sin_addr=inet_addr("127.0.0.1")}, 16) = 0'
  ].join('\n')
  assert.equal(verify(report, trace).connect, 1)
  for (const [from, to] of [['127.0.0.1', '0.0.0.0'], ['htons(0)', 'htons(4777)'], ['37141', '37143'], ['SOCK_STREAM', 'SOCK_DGRAM']]) {
    assert.throws(() => verify(report, trace.replace(from, to)))
  }
  assert.throws(() => verify(report, trace + '\n' + socket))
})
