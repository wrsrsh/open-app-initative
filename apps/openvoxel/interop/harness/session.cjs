'use strict'

const assert = require('node:assert/strict')
const { randomInt, randomBytes } = require('node:crypto')
const { once } = require('node:events')
const mc = require('minecraft-protocol')
const data = require('minecraft-data')

const host = '127.0.0.1'
const username = 'LabVisitor'
const motd = 'Local interop lab'
const kick = 'Local test complete'

// Exercise the fixture with Prismarine's own offline client before comparing
// another implementation. These are always labeled control runs.
async function control (row, mode, port, timeout) {
  const options = { host, port, version: row.version, closeTimeout: timeout, noPongTimeout: timeout }
  if (mode === 'status') {
    const status = await mc.ping(options)
    assert.equal(status.description.text, motd)
    assert.ok(Number.isFinite(status.latency), 'No pong')
    return {
      kind: 'status', ok: true, protocol: status.version.protocol, version: status.version.name,
      players: status.players.online, capacity: status.players.max
    }
  }
  const client = mc.createClient({
    ...options, username, auth: 'offline', profilesFolder: false,
    disableChatSigning: true, hideErrors: true
  })
  const observed = {
    kind: 'join', ok: false, protocol: data(client.version).version.version, joined: false,
    teleports: 0, keepalives: 0, disconnected: false, compression: null, configurations: 0
  }
  client.on('compress', p => { observed.compression = p.threshold })
  client.on('finish_configuration', () => { observed.configurations++ })
  client.on('login', p => {
    observed.entity = p.entityId
    observed.joined = p.entityId === 71
  })
  client.on('position', p => {
    observed.teleports++
    observed.position = [p.x, p.y, p.z]
    observed.rotation = [p.yaw, p.pitch]
    if (p.teleportId !== undefined) {
      client.write('teleport_confirm', { teleportId: p.teleportId })
    } else {
      client.write('position_look', { ...p, stance: p.y + 1.62, onGround: false })
    }
  })
  client.on('keep_alive', () => {
    // The library sends its echo from a listener installed by createClient.
    observed.keepalives++
    if (mode === 'keepalive') client.end()
  })
  client.on('kick_disconnect', p => { observed.disconnected = JSON.stringify(p.reason).includes(kick) })
  await once(client, 'end')
  observed.ok = observed.joined
  return observed
}

function playLogin (row) {
  // Older peer codecs have primitive login fields and no registry fixture.
  // Leave the library's own dimension data in place on newer versions.
  return {
    dimension: 0, difficulty: 1, levelType: 'default', hashedSeed: [0, 7],
    ...data(row.version).loginPacket,
    entityId: 71, isHardcore: false, gameMode: 0, previousGameMode: 0,
    maxPlayers: 1, viewDistance: 4, simulationDistance: 4, reducedDebugInfo: false,
    enableRespawnScreen: true, isDebug: false, isFlat: false, enforcesSecureChat: false
  }
}

function attach (client, row, mode, log) {
  const socket = client.socket
  assert.equal(socket.localAddress, host)
  assert.equal(socket.remoteAddress, host)
  const position = {
    x: randomInt(1, 200) + 0.125, y: 72.25, z: -randomInt(1, 200) - 0.5,
    yaw: 27.5, pitch: -12, flags: 0, dx: 0, dy: 0, dz: 0, onGround: false,
    teleportId: randomInt(128, 0x10000000), dismountVehicle: false
  }
  // Exercise both signs. Force a low bit outside the exact range of JS
  // numbers on i64 so converting the nonce to a float cannot pass.
  const magnitude = row.encoding === 'i64'
    ? (randomBytes(8).readBigUInt64BE() & 0x3fffffffffffffffn) | 0x1000000000000001n
    : randomInt(0x200000, 0x7fffffff)
  const challenge = mode === 'disconnect' ? -magnitude : magnitude

  // Observe names only, never store registry payloads, login profiles or chat.
  const send = client.write.bind(client)
  client.write = (name, packet) => {
    log.events.push('>' + name)
    if (name === 'compress') log.threshold = packet.threshold
    if (name === 'ping') log.pong = String(packet.time)
    return send(name, packet)
  }
  client.on('packet', (p, { name }) => {
    log.events.push('<' + name)
    if (name === 'set_protocol') {
      log.protocol = p.protocolVersion
      log.nextState = p.nextState
      log.endpointMatched = p.serverHost === host && p.serverPort === log.port
    }
    if (name === 'ping') log.ping = String(p.time)
  })
  client.on('state', state => { log.states.push(state) })
  client.on('login_start', p => { log.visitor = p.username === username })

  function expectReply () {
    log.position = [position.x, position.y, position.z]
    log.rotation = [position.yaw, position.pitch]
    client.once(row.position, p => {
      if (row.position === 'teleport_confirm') {
        log.teleport = position.teleportId
        log.confirmation = p.teleportId
        log.positionMatched = p.teleportId === position.teleportId
      } else {
        log.positionMatched = ['x', 'y', 'z', 'yaw', 'pitch'].every(key => p[key] === position[key])
      }
      if (!log.positionMatched) {
        client.end('Incorrect position reply')
        return
      }
      log.challenge = String(challenge)
      client.once('keep_alive', echo => {
        log.echo = String(echo.keepAliveId)
        if (mode === 'disconnect') client.end(kick)
      })
      client.write('keep_alive', { keepAliveId: challenge })
    })
    client.write('login', playLogin(row))
    client.write('position', position)
  }
  return expectReply
}

function check (row, mode, log, result) {
  assert.equal(log.protocol, row.protocol, 'Wrong client handshake protocol')
  assert.equal(log.nextState, mode === 'status' ? 1 : 2)
  assert.equal(log.endpointMatched, true, 'Client handshake did not address this socket')
  assert.equal(result?.ok, true, 'Client reported failure')
  assert.equal(result.protocol, row.protocol, 'Wrong client JSON protocol')
  if (mode === 'status') {
    assert.equal(result.kind, 'status')
    assert.equal(result.version, row.version)
    assert.equal(result.players, 0)
    assert.equal(result.capacity, 1)
    assert.deepEqual(log.states, ['status'])
    assert.deepEqual(log.events, ['<set_protocol', '<ping_start', '>server_info', '<ping', '>ping'])
    assert.ok(log.ping && log.ping === log.pong, 'Status ping was not answered')
    return
  }
  assert.deepEqual(log.states, row.configuration ? ['login', 'configuration', 'play'] : ['login', 'play'])
  assert.equal(log.visitor, true, 'Login username mismatch')
  assert.equal(log.loggedIn, true, 'Peer did not accept login')
  assert.equal(log.enteredPlay, true, 'Play was never entered')
  const expected = ['<set_protocol', '<login_start']
  if (row.protocol >= 47) {
    assert.equal(log.threshold, 256)
    expected.push('>compress')
  }
  expected.push('>success')
  if (row.configuration) {
    expected.push('<login_acknowledged', '>registry_data', '>finish_configuration', '<finish_configuration')
  }
  expected.push('>login', '>position', '<' + row.position, '>keep_alive', '<keep_alive')
  if (mode === 'disconnect') expected.push('>kick_disconnect')
  let index = 0
  for (const event of log.events) {
    if (event === expected[index]) index++
  }
  assert.equal(index, expected.length, 'Missing or out-of-order ' + expected[index])
  assert.equal(log.events.filter(e => e === '<keep_alive').length, 1, 'Duplicate echo')
  assert.equal(log.positionMatched, true, 'Incorrect position reply')
  if (row.position === 'teleport_confirm') assert.equal(log.confirmation, log.teleport)
  assert.ok(log.challenge && log.challenge === log.echo, 'Keepalive did not round-trip exactly')
  assert.equal(result.kind, 'join')
  assert.equal(result.joined, true, 'Client did not confirm Play JOIN')
  assert.equal(result.entity, 71)
  assert.equal(result.compression, log.threshold ?? null)
  assert.equal(result.configurations, row.configuration ? 1 : 0)
  assert.deepEqual(result.position, log.position)
  assert.deepEqual(result.rotation, log.rotation)
  assert.equal(result.keepalives, 1)
  assert.equal(result.teleports, 1)
  assert.equal(result.disconnected, mode === 'disconnect')
}

async function exercise (row, mode, launch, timeout) {
  const peer = { states: [], events: [] }
  const test = { mode, ok: false, peer }
  const start = performance.now()
  let server, timer
  const closed = Promise.withResolvers()
  try {
    server = mc.createServer({
      host, port: 0, version: row.version, motd, maxPlayers: 1, socketType: 'tcp',
      'online-mode': false, enforceSecureProfile: false, keepAlive: false,
      kickTimeout: timeout, hideErrors: true,
      errorHandler: (client, error) => {
        closed.reject(error)
        client.socket.destroy()
      }
    })
    await once(server, 'listening')
    const address = server.socketServer.address()
    assert.equal(address.address, host)
    assert.ok(address.port > 0)
    peer.port = address.port
    server.on('error', closed.reject)
    server.on('connection', client => {
      try {
        if (peer.connected) throw new Error('Unexpected second connection')
        peer.connected = true
        client.socket.once('close', closed.resolve)
        const play = attach(client, row, mode, peer)
        server.once('login', () => { peer.loggedIn = true })
        server.once('playerJoin', () => {
          try {
            peer.enteredPlay = client.state === mc.states.PLAY
            play()
          } catch (e) {
            closed.reject(e)
          }
        })
      } catch (e) {
        closed.reject(e)
        client.socket.destroy()
      }
    })
    const deadline = new Promise((resolve, reject) => {
      timer = setTimeout(() => reject(new Error('Timed out waiting for client and peer')), timeout + 250)
    })
    const exchange = launch(row, mode, address.port, timeout).then(value => { test.client = value })
    await Promise.race([Promise.all([exchange, closed.promise]), deadline])
    check(row, mode, peer, test.client)
    test.ok = true
  } catch (e) {
    test.error = e.message.slice(0, 480)
  } finally {
    clearTimeout(timer)
    if (server?.socketServer.listening) {
      for (const client of Object.values(server.clients)) client.socket.destroy()
      await new Promise(resolve => server.socketServer.close(resolve))
    }
  }
  test.ms = Math.round(performance.now() - start)
  return test
}

module.exports = { exercise, control, check }
