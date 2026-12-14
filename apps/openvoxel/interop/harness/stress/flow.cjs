'use strict'

const assert = require('node:assert/strict')
const { randomInt, randomUUID } = require('node:crypto')
const { setTimeout: wait } = require('node:timers/promises')
const nbt = require('prismarine-nbt')
const { wrap } = require('../schema-wire.cjs')
const { prefix } = require('./link.cjs')

const username = 'LabVisitor'
const host = '127.0.0.1'

function challenge (number, index) {
  // Include signed endpoints and values that do not fit exactly in a double.
  if (number >= 340) {
    if (index === 0) return -(1n << 63n)
    if (index === 1) return (1n << 63n) - 1n
    const value = (1n << 60n) | BigInt(randomInt(0x1000000)) | 1n
    return index % 2 ? -value : value
  }
  if (index === 0) return -2147483648
  if (index === 1) return 2147483647
  const value = randomInt(1, 0x7fffffff)
  return index % 2 ? -value : value
}

function target (id, index, last) {
  // Test all five relative axes separately and together. Values are exactly
  // representable for both f32 and f64, so a mismatch is meaningful.
  const mask = id < 47 ? 0 : [0, 1, 2, 4, 8, 16, 31, 21][index % 8]
  const keys = ['x', 'y', 'z', 'yaw', 'pitch']
  const params = {
    dx: 0, dy: 0, dz: 0, onGround: false, dismountVehicle: false,
    teleportId: index + 32766, flags: id >= 766 ? {} : mask
  }
  const pose = [index * 0.25, 68 + (index % 4), -3.5, index % 90, -7.5]
  for (const [i, key] of keys.entries()) {
    const relative = !!(mask & (1 << i))
    if (id >= 766) params.flags[key] = relative
    params[key] = relative ? (i + 1) * 0.25 : pose[i]
    if (relative) pose[i] = last[i] + params[key]
  }
  return { params, pose }
}

function playLogin (link, entityId) {
  return {
    dimension: 0, difficulty: 1, levelType: 'default', hashedSeed: [0, 11],
    isHardcore: false, worldNames: ['interop:lab'],
    worldState: {
      dimension: 0, name: 'interop:lab', gamemode: 'survival', previousGamemode: 0,
      hashedSeed: 11n, isFlat: true, isDebug: false, portalCooldown: 0, seaLevel: 60
    },
    ...link.row.template,
    entityId, gameMode: 0, previousGameMode: 0, maxPlayers: 1,
    viewDistance: 4, simulationDistance: 4, doLimitedCrafting: false,
    reducedDebugInfo: false, enableRespawnScreen: true,
    isDebug: false, isFlat: true, onlineMode: false, enforcesSecureChat: false
  }
}

async function status (link, scenario) {
  link.enter('status')
  await link.read('ping_start')
  const info = link.frame('server_info', { response: JSON.stringify({
    version: { name: link.row.version, protocol: link.id },
    players: { online: 0, max: 1, sample: [] }, description: { text: 'Lab '.repeat(90) }
  }) })
  if (scenario === 'trickle-status') {
    // More partial bytes keep arriving before a per-read timeout could
    // expire. A total session deadline should still stop the client.
    for (let i = 0; i < 8 && !link.socket.destroyed; i++) {
      await link.write(info.subarray(i, i + 1))
      await wait(58)
    }
    return
  }
  await link.fragmented(info)
  const ping = await link.read('ping')
  const time = scenario === 'wrong-pong' ? BigInt(ping.time) + 1n : ping.time
  await link.fragmented(link.frame('ping', { time }))
}

async function login (link, scenario) {
  link.enter('login')
  const hello = await link.read('login_start')
  assert.equal(hello.username, username)
  if (scenario === 'stall-login') return false
  if (scenario === 'auth' || scenario === 'encrypted-options') {
    // Synthetic sentinel bytes only. No credential exchange, keys or auth backend.
    const challenge = scenario === 'auth'
      ? link.frame('encryption_begin', {
        salt: 1n, serverId: '', publicKey: Buffer.alloc(32, 7),
        verifyToken: Buffer.of(1, 2, 3, 4), shouldAuthenticate: true
      })
      : link.frame('apply_options', { options: 1 })
    link.log.bytesBeforeRefusal = link.socket.bytesRead
    await link.fragmented(challenge)
    return false
  }
  const uuid = hello.playerUUID ?? randomUUID()
  const options = link.id === 778 ? 2 : 0
  const success = {
    username, uuid: link.id === 4 ? uuid.replaceAll('-', '') : uuid,
    properties: [], strictErrorHandling: false, sessionId: randomUUID(), options
  }
  if (scenario === 'cut-login') {
    await link.cut('success', { ...success, options: 0 })
    return false
  }
  if (scenario === 'bad-uuid') {
    // Before protocol 735 the identity is a text UUID. This has 32 hex
    // digits but is neither a compact nor a hyphenated identifier.
    const invalid = link.frame('success', { ...success, uuid: '--' + uuid.replaceAll('-', '') })
    link.enter('play')
    await link.batch(invalid, link.frame('login', playLogin(link, 71)))
    return false
  }
  if (link.id >= 47) {
    const threshold = link.id % 2 ? 9 : 0
    const staged = link.frame('compress', { threshold })
    if (link.id !== 778) link.threshold = threshold
    // Coalesce the old-format setup and the first new-format frame.
    // Protocol 778 switches formats only after the acknowledgement.
    await link.batch(staged, link.frame('success', success))
    if (link.id >= 764) await link.read('login_acknowledged')
    link.threshold = threshold
  } else {
    await link.fragmented(link.frame('success', success))
  }
  return true
}

function transfer (link) {
  // No configurable destination. A second connection to this same listener
  // is rejected and fails the test, even if the client subsequently exits.
  return link.frame('transfer', { host, port: link.log.port, properties: [] })
}

async function cookie (link) {
  const key = 'interop:absent'
  await link.batch(
    link.frame('cookie_request', { cookie: key }),
    link.frame('ping', { id: 135 })
  )
  const response = await link.read('cookie_response')
  assert.equal(response.key, key)
  assert.ok(response.value == null, 'Expected an absent cookie value')
  assert.equal((await link.read('pong')).id, 135)
  link.log.emptyCookies = (link.log.emptyCookies ?? 0) + 1
}

async function configuration (link, scenario) {
  link.enter('configuration')
  await link.read('settings')
  if (scenario === 'stall-configuration') return false
  if (scenario === 'config-transfer' || scenario === 'decline-terms') {
    link.log.bytesBeforeRefusal = link.socket.bytesRead
    await link.write(scenario === 'config-transfer' ? transfer(link)
      : link.frame('code_of_conduct', { contents: 'Synthetic prompt. Do not accept.' }))
    return false
  }
  if (scenario === 'empty-cookie') await cookie(link)
  const token = challenge(link.id, 8)
  const entries = link.id < 766
    ? { codec: nbt.comp({}) }
    : { id: 'interop:fixture', entries: [{ key: 'interop:example', value: nbt.comp({}) }] }
  await link.batch(
    link.frame('keep_alive', { keepAliveId: token }),
    link.frame('ping', { id: -231 }),
    link.frame('registry_data', entries),
    link.frame('finish_configuration')
  )
  assert.equal(String((await link.read('keep_alive')).keepAliveId), String(token))
  assert.equal((await link.read('pong')).id, -231)
  await link.read('finish_configuration')
  return true
}

async function enterPlay (link, scenario, entity) {
  if (link.id >= 764 && !await configuration(link, scenario)) return false
  link.enter('play')
  const params = playLogin(link, entity)
  if (scenario === 'short-join') {
    // Retain only the entity and the very next field. The outer framing is
    // complete, but no version has a complete JOIN this short.
    const packet = link.packet('login', params)
    await link.write(prefix(wrap(packet.subarray(0, 6), link.threshold)))
    return false
  }
  await link.fragmented(link.frame('login', params))
  if (link.id < 764) await link.read('settings')
  if (scenario === 'stall-play') return false
  if (scenario === 'play-transfer') {
    link.log.bytesBeforeRefusal = link.socket.bytesRead
    await link.batch(transfer(link), link.frame('kick_disconnect', { reason: nbt.string('Closed') }))
    return false
  }
  if (scenario === 'empty-cookie') {
    await cookie(link)
    await link.fragmented(link.frame('kick_disconnect', { reason: nbt.string('Closed') }))
    return false
  }
  if (scenario === 'cut-play') {
    await link.cut('keep_alive', { keepAliveId: challenge(link.id, 0) })
    return false
  }
  if (scenario === 'short-kick' || scenario === 'bad-reason') {
    // The pre-NBT string has a correct byte length but invalid JSON.
    // The NBT text tag declares one byte more than is present.
    const reason = link.id >= 765 ? nbt.string('Done') : '{"text":"Done"'
    const all = link.packet('kick_disconnect', { reason })
    const packet = scenario === 'short-kick' ? all.subarray(0, 1)
      : link.id >= 765 ? all.subarray(0, -1) : all
    await link.write(prefix(wrap(packet, link.threshold)))
    return false
  }
  return true
}

async function controls (link, rounds, interval) {
  const log = link.log
  log.echoes = log.positions = log.pongs = 0
  let current = [0, 0, 0, 0, 0]
  let initial = true
  // Re-enter with at least one relative coordinate after the pose reset.
  const midpoint = Math.floor(rounds / 2) | 1
  for (let n = 0; n < rounds; n++) {
    if (interval && n > 0) await wait(interval)
    if (link.id >= 764 && n === midpoint) {
      await link.write(link.frame('start_configuration'))
      await link.read('configuration_acknowledged')
      await enterPlay(link, 'soak', 72)
      current = [0, 0, 0, 0, 0]
      initial = true
    }
    const sample = target(link.id, n, current)
    const nonce = challenge(link.id, n)
    const pair = [
      link.frame('position', sample.params),
      link.frame('keep_alive', { keepAliveId: nonce })
    ]
    const ping = link.id >= 755 && n % 8 === 0
    if (ping) pair.push(link.frame('ping', { id: -97 - n }))
    if (n === 0 || n === rounds - 1) await link.fragmented(Buffer.concat(pair))
    else await link.batch(...pair)
    const legacy = link.id < 107
    const reply = await link.read(legacy ? 'position_look' : 'teleport_confirm')
    if (!legacy) assert.equal(reply.teleportId, sample.params.teleportId)
    if (legacy || link.id >= 777) {
      assert.deepEqual([reply.x, reply.y, reply.z, reply.yRot ?? reply.yaw, reply.xRot ?? reply.pitch], sample.pose)
    }
    if (link.id < 47) assert.equal(reply.stance, reply.y + 1.62)
    if (initial && link.id >= 769) await link.read('player_loaded')
    initial = false
    current = sample.pose
    log.positions++
    const echo = await link.read('keep_alive')
    assert.equal(String(echo.keepAliveId), String(nonce))
    log.echoes++
    if (ping) {
      assert.equal((await link.read('pong')).id, -97 - n)
      log.pongs++
    }
  }
  if (link.id >= 764) {
    await link.batch(link.frame('chunk_batch_start'), link.frame('chunk_batch_finished', { batchSize: 0 }))
    const feedback = await link.read('chunk_batch_received')
    assert.ok(Number.isFinite(feedback.chunksPerTick) && feedback.chunksPerTick > 0)
    log.chunksPerTick = feedback.chunksPerTick
  }
  log.finalPose = current
  const text = 'Lab complete'
  const reason = link.id >= 765 ? nbt.comp({ text: nbt.string(text) }) : JSON.stringify({ text })
  await link.fragmented(link.frame('kick_disconnect', { reason }))
}

async function serve (link, plan, rounds, interval) {
  const h = await link.read('set_protocol')
  assert.equal(h.protocolVersion, link.id)
  assert.equal(h.serverHost, host)
  assert.equal(h.serverPort, link.log.port)
  assert.equal(h.nextState, plan.status ? 1 : 2)
  if (plan.status) return status(link, plan.name)
  if (!await login(link, plan.name)) return
  if (!await enterPlay(link, plan.name, 71)) return
  await controls(link, rounds, interval)
}

module.exports = { host, username, serve, challenge, target }
