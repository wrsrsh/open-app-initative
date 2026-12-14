'use strict'

// This peer has its own clock and packet codecs. Keep each sample on one
// fresh connection. Do not introduce artificial pauses in the entry path.
const assert = require('node:assert/strict')
const { randomUUID } = require('node:crypto')
const { setTimeout: wait } = require('node:timers/promises')
const nbt = require('prismarine-nbt')
const { Link } = require('../stress/link.cjs')
const { target, challenge, host, username } = require('../stress/flow.cjs')

const now = () => Math.round(performance.now() * 1000)
const pairs = 24
const gapMs = 15
const modes = ['status', 'join', 'keepalive', 'soak']

function rounds (mode) {
  return mode === 'soak' ? pairs : mode === 'keepalive' ? 1 : 0
}

async function status (link, metrics, accepted) {
  link.enter('status')
  await link.read('ping_start')
  const info = link.frame('server_info', { response: JSON.stringify({
    version: { name: link.row.version, protocol: link.id },
    players: { online: 0, max: 1, sample: [] }, description: { text: 'Local clock' }
  }) })
  metrics.acceptToInfoUs = now() - accepted
  await link.write(info)
  const ping = await link.read('ping')
  await link.write(link.frame('ping', ping))
  metrics.acceptToPongUs = now() - accepted
}

async function enter (link, metrics, accepted) {
  link.enter('login')
  const hello = await link.read('login_start')
  const received = now()
  assert.equal(hello.username, username)
  metrics.acceptToHelloUs = received - accepted
  const packets = []
  const threshold = link.id === 5 ? null : 16
  if (threshold !== null) packets.push(link.frame('compress', { threshold }))
  if (link.id !== 778) link.threshold = threshold
  packets.push(link.frame('success', {
    uuid: hello.playerUUID ?? randomUUID(), username, properties: [],
    strictErrorHandling: false, sessionId: randomUUID(), options: 2
  }))
  const sendSuccess = now()
  metrics.fixtureHelloToWriteUs = sendSuccess - received
  await link.write(Buffer.concat(packets))
  if (link.id >= 764) {
    await link.read('login_acknowledged')
    const ack = now()
    metrics.successToAckUs = ack - sendSuccess
    link.threshold = threshold
    link.enter('configuration')
    await link.read('settings')
    const entries = link.id === 764
      ? { codec: nbt.comp({}) }
      : { id: 'interop:fixture', entries: [{ key: 'interop:sample', value: nbt.comp({}) }] }
    await link.batch(link.frame('registry_data', entries), link.frame('finish_configuration'))
    await link.read('finish_configuration')
    metrics.configurationUs = now() - ack
  }
  link.enter('play')
  const entry = link.frame('login', {
    dimension: 0, difficulty: 1, levelType: 'default', hashedSeed: [0, 11],
    isHardcore: false, worldNames: ['interop:lab'],
    worldState: {
      dimension: 0, name: 'interop:lab', gamemode: 'survival', previousGamemode: 0,
      hashedSeed: 11n, isFlat: true, isDebug: false, portalCooldown: 0, seaLevel: 60
    },
    ...link.row.template,
    entityId: 71, gameMode: 0, previousGameMode: 0, maxPlayers: 1,
    viewDistance: 4, simulationDistance: 4, doLimitedCrafting: false,
    reducedDebugInfo: false, enableRespawnScreen: true,
    isDebug: false, isFlat: true, onlineMode: false, enforcesSecureChat: false
  })
  metrics.acceptToJoinWriteUs = now() - accepted
  await link.write(entry)
  if (link.id < 764) await link.read('settings')
}

async function controls (link, mode, sample) {
  const { metrics, peer } = sample
  let pose = [0, 0, 0, 0, 0]
  const timing = []
  let slept = 0
  for (let n = 0; n < rounds(mode); n++) {
    if (n) {
      const start = now()
      await wait(gapMs)
      slept += now() - start
    }
    const position = target(link.id, n, pose)
    const nonce = challenge(link.id, n)
    const batch = Buffer.concat([
      link.frame('position', position.params),
      link.frame('keep_alive', { keepAliveId: nonce })
    ])
    const start = now()
    await link.write(batch)
    const legacy = link.id < 107
    const reply = await link.read(legacy ? 'position_look' : 'teleport_confirm')
    if (n === 0 && link.id >= 769) await link.read('player_loaded')
    const echo = await link.read('keep_alive')
    timing.push(now() - start)
    pose = position.pose
    if (!legacy) assert.equal(reply.teleportId, position.params.teleportId)
    if (legacy || link.id >= 777) {
      assert.deepEqual([reply.x, reply.y, reply.z, reply.yRot ?? reply.yaw, reply.xRot ?? reply.pitch], pose)
    }
    if (link.id === 5) assert.equal(reply.stance, reply.y + 1.62)
    assert.equal(String(echo.keepAliveId), String(nonce))
  }
  peer.pairUs = timing
  peer.pose = pose
  metrics.firstPairUs = timing[0]
  if (mode === 'soak') {
    metrics.fixtureWaitUs = slept
    const text = 'Session complete'
    const reason = link.id < 765 ? JSON.stringify({ text }) : nbt.comp({ text: nbt.string(text) })
    await link.write(link.frame('kick_disconnect', { reason }))
  }
}

async function visit (socket, row, sample, accepted) {
  const { mode, peer, metrics } = sample
  assert.equal(socket.localAddress, host)
  assert.equal(socket.remoteAddress, host)
  const link = new Link(socket, row, peer)
  const hello = await link.read('set_protocol')
  assert.equal(hello.protocolVersion, row.protocol)
  assert.equal(hello.serverHost, host)
  assert.equal(hello.serverPort, peer.port)
  assert.equal(hello.nextState, mode === 'status' ? 1 : 2)
  if (mode === 'status') return status(link, metrics, accepted)
  await enter(link, metrics, accepted)
  if (rounds(mode)) await controls(link, mode, sample)
}

module.exports = { modes, now, rounds, pairs, gapMs, visit }
