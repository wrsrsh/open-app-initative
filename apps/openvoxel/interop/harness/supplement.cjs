'use strict'

const assert = require('node:assert/strict')
const { createHash, randomInt, randomUUID } = require('node:crypto')
const { readFileSync, realpathSync, writeFileSync } = require('node:fs')
const { createServer } = require('node:net')
const { once } = require('node:events')
const { parseArgs } = require('node:util')
const nbt = require('prismarine-nbt')
const { codecs, wire } = require('./schema-wire.cjs')
const { runBinary } = require('./peer.cjs')
const sources = require('./schema-sources.json')

const host = '127.0.0.1'
const timeout = 5000
const username = 'LabVisitor'
const threshold = 16

async function login (channel, row, mode) {
  const id = row.protocol
  const start = await channel.read('login_start')
  assert.equal(start.username, username)
  const uuid = start.playerUUID || randomUUID()
  if (id !== 4) channel.write('compress', { threshold })
  const early = id === 778 && mode === 'disconnect'
  if (early) {
    channel.write('apply_options', { options: 2 })
    await channel.read('options_applied')
    channel.compress(threshold)
  } else if (id !== 4 && id !== 778) {
    channel.compress(threshold)
  }
  channel.write('success', {
    uuid: id === 4 ? uuid.replaceAll('-', '') : uuid,
    username, properties: [], sessionId: randomUUID(), options: 2
  })
  if (id >= 776) {
    await channel.read('login_acknowledged')
    if (id === 778 && !early) channel.compress(threshold)
    channel.enter('configuration')
    channel.write('select_known_packs', { packs: [{ namespace: 'interop', id: 'fixture', version: '1' }] })
    const packs = await channel.read('select_known_packs')
    assert.deepEqual(packs.packs, [])
    channel.write('registry_data', {
      id: 'interop:sample',
      entries: [{ key: 'interop:fixture', value: nbt.comp({ sample: nbt.int(1) }) }]
    })
    channel.write('finish_configuration')
    await channel.read('finish_configuration')
  }
  channel.enter('play')
  channel.write('login', {
    entityId: 71, gameMode: 0, difficulty: 0, dimension: 0, maxPlayers: 1, levelType: 'default',
    isHardcore: false, viewDistance: 4, reducedDebugInfo: false, doLimitedCrafting: false,
    simulationDistance: 4, worldNames: ['interop:fixture'], enableRespawnScreen: true,
    worldState: {
      name: 'interop:fixture', dimension: 0, hashedSeed: 3n, gamemode: 'survival',
      previousGamemode: 0, isDebug: false, isFlat: true, portalCooldown: 0, seaLevel: 60
    },
    onlineMode: false, enforcesSecureChat: false
  })
}

async function visit (channel, row, mode, log) {
  const handshake = await channel.read('set_protocol')
  assert.equal(handshake.protocolVersion, row.protocol)
  assert.equal(handshake.serverHost, host)
  assert.equal(handshake.serverPort, log.port)
  assert.equal(handshake.nextState, mode === 'status' ? 1 : 2)
  log.protocol = handshake.protocolVersion
  if (mode === 'status') {
    channel.enter('status')
    await channel.read('ping_start')
    channel.write('server_info', { response: JSON.stringify({
      version: { name: row.version, protocol: row.protocol },
      players: { online: 0, max: 1, sample: [] }, description: { text: 'Community schema check' }
    }) })
    const ping = await channel.read('ping')
    log.ping = String(ping.time)
    channel.write('ping', ping)
    return
  }
  channel.enter('login')
  await login(channel, row, mode)
  const target = {
    x: randomInt(1, 200) + 0.25, y: 78, z: -randomInt(1, 200) - 0.5, yaw: 17.5, pitch: -2.25,
    dx: 0, dy: 0, dz: 0, flags: 0, onGround: false, teleportId: randomInt(128, 0x1000000)
  }
  channel.write('position', target)
  const legacy = row.protocol === 4
  const reply = await channel.read(legacy ? 'position_look' : 'teleport_confirm')
  log.position = [target.x, target.y, target.z]
  log.rotation = [target.yaw, target.pitch]
  if (!legacy) {
    log.teleport = target.teleportId
    log.confirmation = reply.teleportId
    assert.equal(log.confirmation, log.teleport)
  }
  if (legacy || row.protocol >= 777) {
    assert.deepEqual([reply.x, reply.y, reply.z], log.position)
    assert.deepEqual([reply.yRot ?? reply.yaw, reply.xRot ?? reply.pitch], log.rotation)
    log.coordinatesConfirmed = true
  }
  const value = randomInt(0x200000, 0x7fffffff)
  const magnitude = row.protocol >= 485 ? (1n << 60n) | BigInt(value) | 1n : value
  const challenge = mode === 'keepalive' ? magnitude : -magnitude
  log.challenge = String(challenge)
  channel.write('keep_alive', { keepAliveId: challenge })
  log.echo = String((await channel.read('keep_alive')).keepAliveId)
  assert.equal(log.echo, log.challenge)
  if (mode === 'disconnect') {
    const text = 'Community schema check complete'
    const reason = row.protocol >= 776 ? nbt.comp({ text: nbt.string(text) }) : JSON.stringify({ text })
    channel.write('kick_disconnect', { reason })
  }
}

async function exercise (row, codec, mode, binary) {
  const peer = { states: [], events: [] }
  const test = { mode, ok: false, peer }
  const server = createServer()
  let connection, timer
  const accepted = Promise.withResolvers()
  server.on('connection', socket => {
    if (connection) {
      socket.destroy()
      accepted.reject(new Error('Unexpected additional connection'))
      return
    }
    connection = socket
    socket.on('error', accepted.reject)
    const channel = wire(socket, codec, peer)
    const serve = async () => {
      assert.equal(socket.localAddress, host)
      assert.equal(socket.remoteAddress, host)
      await visit(channel, row, mode, peer)
      channel.end()
    }
    serve().then(accepted.resolve, accepted.reject)
  })
  try {
    server.listen(0, host)
    await once(server, 'listening')
    const address = server.address()
    assert.equal(address.address, host)
    peer.port = address.port
    const deadline = new Promise((resolve, reject) => {
      timer = setTimeout(() => reject(new Error('Session timeout')), timeout + 250)
    })
    const client = runBinary(binary, row, mode, address.port, timeout).then(result => { test.client = result })
    await Promise.race([Promise.all([accepted.promise, client]), deadline])
    const result = test.client
    assert.equal(result.ok, true)
    assert.equal(result.protocol, row.protocol)
    if (mode === 'status') {
      assert.equal(result.kind, 'status')
      assert.equal(result.version, row.version)
      assert.equal(result.capacity, 1)
      assert.equal(result.players, 0)
    } else {
      assert.equal(result.kind, 'join')
      assert.equal(result.joined, true)
      assert.equal(result.entity, 71)
      assert.equal(result.teleports, 1)
      assert.deepEqual(result.position, peer.position)
      assert.deepEqual(result.rotation, peer.rotation)
      assert.equal(result.configurations, row.protocol >= 776 ? 1 : 0)
      assert.equal(result.compression, peer.threshold ?? null)
      assert.equal(result.keepalives, 1)
      assert.equal(result.disconnected, mode === 'disconnect')
    }
    test.ok = true
  } catch (error) {
    test.error = error.message.slice(0, 440)
  } finally {
    clearTimeout(timer)
    connection?.destroy()
    await new Promise(resolve => server.close(resolve))
  }
  return test
}

async function main () {
  const { values } = parseArgs({ options: {
    client: { type: 'string' }, schemas: { type: 'string' }, report: { type: 'string' }
  } })
  assert.ok(values.client && values.schemas && values.report,
    'node supplement.cjs --client PATH --schemas DIRECTORY --report NEW_FILE.json')
  const binary = realpathSync(values.client)
  const fingerprint = () => createHash('sha256').update(readFileSync(binary)).digest('hex')
  const dependencies = {
    'minecraft-protocol': '1.68.0', protodef: '1.19.0', 'prismarine-nbt': '2.8.0'
  }
  for (const [name, version] of Object.entries(dependencies)) {
    assert.equal(require(name + '/package.json').version, version)
  }
  const report = {
    kind: 'supplementary-schema-fixture', host, node: process.version, dependencies,
    started: new Date().toISOString(), binary: { sha256: fingerprint() }, protocols: []
  }
  const fixtures = sources.map(row => [row, codecs(values.schemas, row)])
  for (const [row, codec] of fixtures) {
    const tests = []
    for (const mode of ['status', 'keepalive', 'disconnect']) {
      const test = await exercise(row, codec, mode, binary)
      tests.push(test)
      console.error(row.protocol, mode, test.ok ? 'OK' : test.error)
    }
    report.protocols.push({ ...row, ok: tests.every(test => test.ok), tests })
  }
  assert.equal(fingerprint(), report.binary.sha256, 'Binary changed during the run')
  report.finished = new Date().toISOString()
  report.passed = report.protocols.filter(p => p.ok).length
  writeFileSync(values.report, JSON.stringify(report, null, 2) + '\n', { mode: 0o600, flag: 'wx' })
  if (report.passed !== fixtures.length) process.exitCode = 1
}

main().catch(error => {
  console.error(error.message)
  process.exitCode = 2
})
