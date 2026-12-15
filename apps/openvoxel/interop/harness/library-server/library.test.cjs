'use strict'

const test = require('node:test')
const assert = require('node:assert/strict')
const { EventEmitter } = require('node:events')
const { deflateSync } = require('node:zlib')
const { argumentsFor } = require('./run.cjs')
const { host, modes, catalogue, options, command, validate, summary } = require('./matrix.cjs')
const { body, observe } = require('./observe.cjs')
const { verify, verifyReceipts } = require('./audit.cjs')
const pins = require('../monitor/pins.json')

const modern = { protocol: 775, version: '26.1', canonical: '26.1' }
const legacy = { protocol: 5, version: '1.7', canonical: '1.7.10' }

test('the catalogue does not count aliases or a prerelease as separate released wire IDs', () => {
  const ids = { '1.7': 5, '1.7.10': 5, '1.20': 763, '1.20.1': 763, '1.9.1-pre2': 108, '1.14': 477 }
  function data (name) {
    if (name === 4) name = '1.7'
    if (name === 485) name = '1.14'
    if (!ids[name]) return undefined
    return {
      version: { version: ids[name], minecraftVersion: name === '1.7' ? '1.7.10' : name },
      protocol: { play: { toClient: { types: { packet_login: true } } } }
    }
  }
  data.versions = { pc: [4, 5, 108, 485, 763, 778].map(version => ({
    version, usesNetty: true, minecraftVersion: '1.2.3'
  })) }
  const result = catalogue({ supportedVersions: ['1.7', '1.20', '1.20.1'] }, data)
  assert.deepEqual(result.rows.map(r => r.protocol), [5, 108, 763, 763])
  assert.equal(result.rows[0].canonical, '1.7.10')
  assert.equal(result.rows[1].source, 'prerelease')
  assert.deepEqual(result.unavailable, [4, 485, 778])
})

test('all modes require ephemeral IPv4 loopback, offline profiles and fixed options', () => {
  const flags = ['--client', 'binary', '--report', 'new.json']
  assert.equal(argumentsFor(flags).suite, 'smoke')
  for (const name of ['host', 'port', 'account', 'name', 'login', 'client']) {
    assert.throws(() => argumentsFor([...flags, '--' + name, 'other']))
  }
  assert.throws(() => argumentsFor([...flags, '--suite', 'unknown']))
  for (const mode of modes) {
    const fixed = options(modern, mode)
    const defaults = options(legacy, mode, true)
    for (const config of [fixed, defaults]) {
      assert.equal(config.host, '127.0.0.1')
      assert.equal(config.port, 0)
      assert.equal(config['online-mode'], false)
      for (const hook of ['beforeLogin', 'beforePing', 'Server', 'customPackets']) assert.ok(!(hook in config))
    }
    assert.equal(fixed.keepAlive, true)
    assert.ok(fixed.checkTimeoutInterval > 0)
    for (const setting of ['keepAlive', 'checkTimeoutInterval', 'kickTimeout']) {
      assert.ok(!(setting in defaults))
    }
  }
  assert.throws(() => command(modern, 'status', 0))
  const automatic = command(modern, 'auto-disconnect', 44881)
  assert.equal(automatic[1], host + ':44881')
  assert.equal(automatic[automatic.indexOf('--protocol') + 1], 'auto')
  assert.equal(automatic[automatic.indexOf('--until') + 1], 'disconnect')
})

test('only playerJoin triggers application writes and the library owns the timer', () => {
  const server = new EventEmitter()
  const client = new EventEmitter()
  client.socket = Object.assign(new EventEmitter(), { localAddress: host, remoteAddress: host })
  client.framer = new EventEmitter()
  client.username = 'LabVisitor'
  client.compressionThreshold = 256
  client.state = 'play'
  const writes = []
  const write = (name, value) => writes.push([name, value])
  client.write = write
  const sockets = new Set()
  const result = { connections: [], mode: 'keepalive' }
  observe(server, { data: () => ({}) }, modern, result, sockets)
  server.emit('connection', client)
  server.emit('login', client)
  assert.deepEqual(writes, [])
  server.emit('playerJoin', client)
  assert.deepEqual(writes.map(([name]) => name), ['login', 'position'])
  assert.equal(client.state, 'play')
  assert.equal(client.write, write)
  client.emit('end')
  client.socket.emit('close')
  assert.equal(sockets.size, 0)
})

test('passive frame checks distinguish negotiated framing from an actual deflated body', () => {
  const readInt = b => ({ value: b[0], size: 1 })
  const envelope = b => Buffer.concat([Buffer.from([b.length]), b])
  const log = { threshold: 32, sentFrames: 0, wireBytes: 0, decodedBytes: 0, compressedFrames: 0 }
  const small = Buffer.from([0, 1, 2])
  assert.deepEqual(body(envelope(small), log, readInt), Buffer.from([1, 2]))
  assert.equal(log.compressedFrames, 0)
  const plain = Buffer.alloc(100, 42)
  const encoded = Buffer.concat([Buffer.from([100]), deflateSync(plain)])
  assert.deepEqual(body(envelope(encoded), log, readInt), plain)
  assert.equal(log.sentFrames, 2)
  assert.equal(log.compressedFrames, 1)
  assert.equal(log.decodedBytes, 102)
  assert.throws(() => body(Buffer.from([9, 1]), log, readInt), /outer-length/)
  assert.throws(() => body(envelope(Buffer.alloc(55)), log, readInt), /uncompressed-threshold/)
  encoded[0] = 101
  assert.throws(() => body(envelope(encoded), log, readInt), /decompressed-size/)
})


function negotiated () {
  const client = {
    ok: true, kind: 'join', protocol: 775, joined: true, joins: 1, configurations: 1,
    entity: 71, disconnected: true, compression: 256, frames_in: 10, frames_out: 7,
    decoded_bytes: 450, teleports: 1, position: [11.25, 71, -3.25], rotation: [24, -6],
    keepalives: 2
  }
  const common = { ended: true, closed: true, endpoint: true }
  const status = {
    ...common, intention: 1, protocol: -1, states: ['status'], statusMatched: true, pongMatched: true,
    sentFrames: 2, receivedFrames: 3
  }
  const play = {
    ...common, intention: 2, protocol: 775, states: ['login', 'configuration', 'play'],
    login: 'login', playerJoin: 'play', offlineProfile: true, settings: 'configuration',
    registryPackets: 1, loginAck: true, configurationAck: true, kick: true, threshold: 256,
    loginThreshold: 256, sentFrames: 10, receivedFrames: 7, decodedBytes: 450, compressedFrames: 1,
    positionMatched: true, challenges: 2,
    echoes: [0, 1].map(latencyMs => ({ width: 8, exact: true, gapUs: 160012, latencyMs }))
  }
  return {
    ok: true, mode: 'auto-disconnect', port: 45678, exit: 0, closed: true, forced: false,
    client, connections: [status, play]
  }
}

test('a client success alone is insufficient for negotiated Play', () => {
  validate(modern, negotiated())
  for (const [reason, change] of [
    ['client-failure', x => { x.exit = 1 }],
    ['client-protocol', x => { x.client.protocol = 774 }],
    ['cleanup', x => { x.forced = true }],
    ['connection', x => { x.connections[1].closed = false }],
    ['status-handshake', x => { x.connections[0].protocol = 775 }],
    ['server-status', x => { x.connections[0].pongMatched = false }],
    ['login-handshake', x => { x.connections[1].protocol = -1 }],
    ['server-states', x => { x.connections[1].states.splice(1, 1) }],
    ['server-events', x => { x.connections[1].playerJoin = 'login' }],
    ['client-settings', x => { x.connections[1].settings = 'play' }],
    ['configuration', x => { x.connections[1].configurationAck = false }],
    ['configuration', x => { x.connections[1].registryPackets = 0 }],
    ['client-play', x => { x.client.joins = 2 }],
    ['disconnect', x => { x.connections[1].kick = false }],
    ['compression', x => { x.connections[1].loginThreshold = 0 }],
    ['frame-counters', x => { x.client.decoded_bytes++ }],
    ['position-reply', x => { x.client.rotation[0] = -6 }],
    ['position-reply', x => { x.connections[1].positionMatched = false }],
    ['keepalive-count', x => { x.connections[1].challenges = 3 }],
    ['keepalive-reply', x => { x.connections[1].echoes[0].width = 4 }],
    ['keepalive-reply', x => { x.connections[1].echoes[0].exact = false }],
    ['keepalive-reply', x => { x.connections[1].echoes[0].exact = 'false' }],
    ['position-reply', x => { x.connections[1].positionMatched = 1 }],
    ['keepalive-reply', x => { x.connections[1].echoes[0].gapUs = 0 }],
    ['keepalive-reply', x => { delete x.connections[1].echoes[0].latencyMs }]
  ]) {
    const result = negotiated()
    change(result)
    assert.throws(() => validate(modern, result), new RegExp(reason))
  }
})

test('totals exclude a failed attempt from completed Play metrics', () => {
  const ok = negotiated()
  const bad = { ...negotiated(), ok: false }
  const counts = summary([{ ...modern, tests: [ok, bad] }])
  assert.deepEqual(counts, {
    labels: 1, protocols: 1, listeners: 2, connections: 4, passed: 1, failed: 1,
    status: 0, negotiated: 1, play: 1, configured: 1, compressionNegotiated: 1,
    compressedSessions: 1, compressedFrames: 1, positions: 1, exactKeepalives: 2, closed: 2
  })
})

// Model the two default-timer rows without opening a listener or loading npm.
function defaultRow (row) {
  const tests = modes.map(mode => {
    const r = negotiated()
    const [status, play] = r.connections
    Object.assign(r, { mode, intervalMs: null })
    if (mode === 'status') {
      status.protocol = row.protocol
      r.connections = [status]
      r.client = {
        ok: true, kind: 'status', mapped: true, players: 0, capacity: 1, ping_us: 42,
        version: row.canonical, protocol: row.protocol
      }
      return r
    }
    if (mode === 'keepalive') {
      r.connections = [play]
      r.client.disconnected = play.kick = false
      r.client.keepalives = play.challenges = 1
      play.echoes.pop()
    }
    if (row === legacy) {
      Object.assign(play, {
        protocol: 5, states: ['login', 'play'], login: 'play', settings: 'play',
        registryPackets: 0, loginAck: false, configurationAck: false, threshold: null,
        loginThreshold: null, compressedFrames: 0
      })
      Object.assign(r.client, { protocol: 5, configurations: 0, compression: null })
      for (const echo of play.echoes) echo.width = 4
    }
    return r
  })
  return { ...row, source: 'advertised', tests }
}

test('saved receipts must match the approved binary, codec list, timers, peer and totals', () => {
  const client = 'a'.repeat(64)
  const rows = [defaultRow(legacy), defaultRow(modern)]
  const report = {
    suite: 'defaults', timer: 'library-defaults', identity: { client, packages: pins.packages },
    rows, summary: summary(rows)
  }
  assert.deepEqual(verifyReceipts(report, client), report.summary)
  for (const [reason, change] of [
    ['client-sha256', r => { r.identity.client = 'b'.repeat(64) }],
    ['package-sha256', r => { r.identity.packages['minecraft-data'] = client }],
    ['codec-plan', r => { r.rows[0].canonical = '1.7.5' }],
    ['codec-plan', r => { r.rows.pop() }],
    ['timer', r => { r.timer = 'library-short-intervals' }],
    ['interval', r => { r.rows[1].tests[1].intervalMs = 110 }],
    ['attempt', r => { r.rows[1].tests[1].ok = false }],
    ['keepalive-reply', r => { r.rows[1].tests[2].connections[1].echoes[1].exact = false }],
    ['frame-counters', r => { r.rows[0].tests[1].client.frames_in++ }],
    ['summary', r => { r.summary.exactKeepalives++ }]
  ]) {
    const copy = JSON.parse(JSON.stringify(report))
    change(copy)
    assert.throws(() => verifyReceipts(copy, client), new RegExp(reason))
  }
})

test('audit reconciles every listener and both phases of the negotiated connection', () => {
  const tests = modes.map((mode, i) => ({
    mode, ok: true, closed: true, forced: false, connections: i === 2 ? [{}, {}] : [{}], port: 45001 + i
  }))
  const report = {
    kind: 'library-server-v1', host, onlineMode: false, ok: true, rows: [{ tests }]
  }
  const socket = '400 socket(AF_INET, SOCK_STREAM|SOCK_CLOEXEC, IPPROTO_IP) = 11'
  const addr = port => '{sa_family=AF_INET, sin_port=htons(' + port + '), sin_addr=inet_addr("127.0.0.1")}'
  const trace = tests.flatMap(test => [
    socket, '400 bind(11, ' + addr(0) + ', 16) = 0', '400 listen(11, 511) = 0',
    ...test.connections.flatMap(() => [socket, '401 connect(11, ' + addr(test.port) + ', 16) = 0'])
  ]).join('\n')
  assert.deepEqual(verify(report, trace), {
    kind: 'library-server-sockets-v1', host, socket: 7, bind: 3, listen: 3, connect: 4
  })
  for (const altered of [
    trace.replace('127.0.0.1', '0.0.0.0'), trace.replace('45001', '45003'),
    trace.replace('htons(0)', 'htons(8000)'), trace.replace('SOCK_STREAM', 'SOCK_DGRAM'),
    trace.slice(0, trace.lastIndexOf('\n')), trace + '\n' + socket
  ]) assert.throws(() => verify(report, altered))
  tests[0].closed = false
  assert.throws(() => verify(report, trace), /incomplete-test/)
})

test('the observer compares raw payloads in send order and rejects a same-length mismatch', () => {
  const server = new EventEmitter()
  const client = new EventEmitter()
  client.socket = Object.assign(new EventEmitter(), { localAddress: host, remoteAddress: host })
  client.framer = new EventEmitter()
  client.state = 'play'
  const result = { connections: [], mode: 'keepalive' }
  // Toy one-byte headers isolate the byte comparison from real packet codecs.
  const library = {
    readInt: b => ({ value: b[0], size: 1 }),
    mc: {
      createDeserializer: () => ({
        proto: {
          parsePacketBuffer: (_, packet) => ({
            metadata: { size: packet.length }, data: { name: 'keep_alive', params: {} }
          })
        }
      })
    }
  }
  observe(server, library, legacy, result, new Set())
  server.emit('connection', client)
  client.emit('state', 'play')
  for (const id of [1, 2]) client.framer.emit('data', Buffer.from([5, 12, 255, 254, 253, id]))
  for (const id of [1, 3]) {
    const packet = Buffer.from([20, 255, 254, 253, id])
    client.emit('packet', {}, { name: 'keep_alive', size: packet.length }, packet, packet)
  }
  const [log] = result.connections
  assert.equal(log.challenges, 2)
  assert.deepEqual(log.echoes.map(e => [e.exact, e.width]), [[true, 4], [false, 4]])
  const position = { x: 11.25, y: 71, z: -3.25, yaw: 24, pitch: -6 }
  const encoded = Buffer.from([0])
  for (const y of [71, 72]) {
    client.emit('packet', { ...position, y }, { name: 'position_look', size: 1 }, encoded, encoded)
    assert.equal(log.positionMatched, y === 71)
  }
})
