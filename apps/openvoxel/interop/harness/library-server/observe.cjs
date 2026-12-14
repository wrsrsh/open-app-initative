'use strict'

const { inflateSync } = require('node:zlib')
const { host, profile } = require('./matrix.cjs')
const { check, reason } = require('../monitor/safe.cjs')

// Observe the library's existing framer output. Do not alter the serializer,
// framer, socket, negotiated state, compression or timer. A frame here still
// has the length VarInt and, when enabled, the compression envelope.
function body (frame, log, readInt) {
  const length = readInt(frame, 0)
  check(frame.length === length.value + length.size, 'outer-length')
  let bytes = frame.subarray(length.size)
  if (log.threshold !== null) {
    const size = readInt(bytes, 0)
    bytes = bytes.subarray(size.size)
    if (size.value === 0) {
      check(bytes.length < log.threshold, 'uncompressed-threshold')
    } else {
      check(size.value >= log.threshold && size.value <= 2097152, 'compressed-threshold')
      bytes = inflateSync(bytes, { maxOutputLength: size.value })
      check(bytes.length === size.value, 'decompressed-size')
      log.compressedFrames++
    }
  }
  log.decodedBytes += bytes.length
  log.wireBytes += frame.length
  log.sentFrames++
  return bytes
}

const position = {
  x: 11.25, y: 71, z: -3.25, yaw: 24, pitch: -6, flags: 0,
  dx: 0, dy: 0, dz: 0, onGround: false, teleportId: 378, dismountVehicle: false
}

// createServer deliberately leaves these application-level packets to its
// user. As in the published server example, keep the registry and dimension
// from the installed library's template. Old formats have primitive fields.
function entry (data) {
  return {
    dimension: 0, difficulty: 1, levelType: 'default', hashedSeed: [0, 7],
    ...data.loginPacket,
    entityId: 71, isHardcore: false, gameMode: 0, previousGameMode: 0,
    maxPlayers: 1, viewDistance: 4, simulationDistance: 4, reducedDebugInfo: false,
    enableRespawnScreen: true, isDebug: false, isFlat: false, enforcesSecureChat: false
  }
}

function observe (server, library, row, result, sockets) {
  const { mc, data, readInt } = library
  const traces = new WeakMap()
  function wrap (client, fn) {
    return (...args) => {
      try {
        fn(...args)
      } catch (error) {
        traces.get(client).failure ??= reason(error)
        client.socket.destroy()
      }
    }
  }

  server.on('connection', client => {
    const log = {
      states: [], threshold: null, sentFrames: 0, receivedFrames: 0, decodedBytes: 0,
      wireBytes: 0, compressedFrames: 0, registryPackets: 0, loginAck: false,
      configurationAck: false, challenges: 0, echoes: [], kick: false
    }
    const socket = client.socket
    result.connections.push(log)
    traces.set(client, log)
    sockets.add(socket)
    socket.once('close', () => {
      log.closed = true
      sockets.delete(socket)
    })
    client.once('end', () => { log.ended = true })
    client.on('error', () => { log.failure ??= 'library-client-error' })
    if (socket.localAddress !== host || socket.remoteAddress !== host ||
        result.connections.length > (result.mode === 'auto-disconnect' ? 2 : 1)) {
      log.failure = 'unexpected-connection'
      socket.destroy()
      return
    }

    const decoders = new Map()
    const queue = []
    let request
    let lastTimer
    const payload = packet => packet.subarray(readInt(packet, 0).size)
    client.on('state', state => {
      log.states.push(state)
      if (state === 'play') lastTimer = performance.now()
    })
    client.framer.on('data', wrap(client, frame => {
      const state = client.state
      if (!decoders.has(state)) {
        const options = { state, version: client.version, isServer: false, noErrorLogging: true }
        decoders.set(state, mc.createDeserializer(options).proto)
      }
      const packet = body(frame, log, readInt)
      const parsed = decoders.get(state).parsePacketBuffer('packet', packet)
      check(parsed.metadata.size === packet.length, 'outgoing-length')
      const { name, params } = parsed.data
      if (name === 'server_info') {
        const info = JSON.parse(params.response)
        log.statusMatched = info.version.protocol === row.protocol &&
          info.version.name === row.canonical && info.players.online === 0 && info.players.max === 1
      } else if (name === 'ping') {
        log.pongMatched = request?.length === 8 && request.equals(payload(packet))
      } else if (name === 'compress') {
        log.threshold = params.threshold
      } else if (name === 'registry_data') {
        log.registryPackets++
      } else if (name === 'keep_alive') {
        check(state === 'play' && log.challenges < 8, 'unexpected-timer')
        const now = performance.now()
        const gapUs = Math.round((now - lastTimer) * 1000)
        queue.push({ bytes: Buffer.from(payload(packet)), gapUs })
        lastTimer = now
        log.challenges++
      } else if (name === 'kick_disconnect') {
        log.kick = true
      }
    }))

    client.on('packet', wrap(client, (params, meta, bytes, full) => {
      check(meta.size === full.length && bytes.length === full.length, 'incoming-length')
      log.receivedFrames++
      switch (meta.name) {
        case 'set_protocol':
          log.endpoint = params.serverHost === host && params.serverPort === socket.localPort
          log.protocol = params.protocolVersion
          log.intention = params.nextState
          break
        case 'ping': request = Buffer.from(payload(full)); break
        case 'login_acknowledged': log.loginAck = true; break
        case 'finish_configuration': log.configurationAck = true; break
        case 'settings': log.settings = meta.state; break
        case 'teleport_confirm':
          log.positionMatched = row.protocol >= 107 && params.teleportId === position.teleportId
          break
        case 'position_look':
          log.positionMatched = row.protocol < 107 &&
            ['x', 'y', 'z', 'yaw', 'pitch'].every(key => params[key] === position[key])
          break
        case 'keep_alive': {
          const expected = queue.shift()
          const actual = payload(full)
          log.echoes.push({
            exact: Boolean(expected?.bytes.equals(actual)), width: actual.length, gapUs: expected?.gapUs
          })
          break
        }
      }
    }))
  })
  server.on('login', client => {
    const log = traces.get(client)
    log.login = client.state
    log.loginThreshold = client.compressionThreshold < 0 ? null : client.compressionThreshold
    log.offlineProfile = client.username === profile && !client.cipher && !client.decipher
  })
  server.on('playerJoin', client => {
    const log = traces.get(client)
    log.playerJoin = client.state
    client.on('keep_alive', wrap(client, () => {
      // The native keepalive listener was installed on entry into Play.
      log.echoes.at(-1).latencyMs = client.latency
      if (result.mode === 'auto-disconnect' && log.echoes.length === 2) client.end('Check complete')
    }))
    client.write('login', entry(data(row.version)))
    client.write('position', { ...position })
  })
}

module.exports = { body, observe }
