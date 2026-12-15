'use strict'

const { check } = require('../monitor/safe.cjs')

const host = '127.0.0.1'
const profile = 'LabVisitor'
const modes = ['status', 'keepalive', 'auto-disconnect']

// Start with the library's public support list. Preserve both advertised
// labels when they share an ID. Only try additional exact-ID codecs by name.
function catalogue (mc, data) {
  const rows = []
  const unavailable = []
  const advertised = new Set()
  function add (version, source) {
    const d = data(version)
    const protocol = d.version.version
    const canonical = d.version.minecraftVersion
    check(data(canonical)?.version.version === protocol, 'codec-alias')
    rows.push({ version, canonical, protocol, source })
    advertised.add(protocol)
  }
  for (const label of mc.supportedVersions) add(label, 'advertised')
  const releases = data.versions.pc.filter(r => r.usesNetty && /^\d+(?:\.\d+){1,2}$/.test(r.minecraftVersion))
  for (const protocol of new Set(releases.map(r => r.version))) {
    if (advertised.has(protocol)) continue
    const codec = data(protocol === 108 ? '1.9.1-pre2' : protocol)
    const version = codec?.version.minecraftVersion
    if (!version || codec.version.version !== protocol || data(version)?.version.version !== protocol ||
      !codec.protocol?.play?.toClient?.types?.packet_login) {
      unavailable.push(protocol)
      continue
    }
    add(version, releases.some(r => r.version === protocol && r.minecraftVersion === version)
      ? 'additional' : 'prerelease')
  }
  rows.sort((a, b) => a.protocol - b.protocol)
  unavailable.sort((a, b) => a - b)
  return { rows, unavailable }
}

function select (all, suite) {
  if (suite === 'advertised') return all.filter(r => r.source === 'advertised')
  if (suite === 'defaults') return all.filter(r => r.source === 'advertised' && [5, 775].includes(r.protocol))
  if (suite === 'smoke') {
    return all.filter(r => r.source === 'advertised' && [5, 47, 340, 760, 764, 775].includes(r.protocol))
  }
  check(suite === 'all', 'invalid-suite')
  return all
}

// Different timer periods give the library enough time for its own setup.
// Neither path sends a keepalive from test code.
function options (row, mode, defaults = false) {
  check(modes.includes(mode), 'invalid-mode')
  return {
    host, port: 0, version: row.version,
    'online-mode': false, hideErrors: true, maxPlayers: 1, motd: 'Local protocol check',
    ...(!defaults && {
      keepAlive: true, checkTimeoutInterval: mode === 'auto-disconnect' ? 160 : 110,
      kickTimeout: 4000
    })
  }
}

function command (row, mode, port, timeout = 5000) {
  check(Number.isInteger(port) && port > 0 && port <= 65535, 'invalid-local-port')
  const auto = mode === 'auto-disconnect'
  const args = [mode === 'status' ? 'status' : 'join', host + ':' + port,
    '--protocol', auto ? 'auto' : String(row.protocol), '--timeout-ms', String(timeout), '--json']
  if (mode !== 'status') args.push('--name', profile, '--until', auto ? 'disconnect' : 'keepalive')
  return args
}

function validate (row, result) {
  const { mode, client, connections, exit } = result
  const auto = mode === 'auto-disconnect'
  const hasStatus = mode !== 'keepalive'
  check(exit === 0 && client?.ok === true, 'client-failure')
  check(client.protocol === row.protocol, 'client-protocol')
  check(result.closed === true && result.forced === false, 'cleanup')
  check(connections.length === (auto ? 2 : 1), 'connection-count')
  for (const c of connections) {
    check(c.ended === true && c.closed === true && !c.failure && c.endpoint === true, 'connection')
    check(c.sentFrames > 0 && c.receivedFrames > 0, 'packet-observation')
  }
  if (hasStatus) {
    const c = connections[0]
    check(c.intention === 1 && c.protocol === (auto ? -1 : row.protocol), 'status-handshake')
    check(c.states.join() === 'status' && c.statusMatched === true && c.pongMatched === true, 'server-status')
    check(c.receivedFrames === 3 && c.sentFrames === 2, 'status-counts')
  }
  if (mode === 'status') {
    check(client.kind === 'status' && client.mapped === true && client.players === 0 && client.capacity === 1 &&
      client.version === row.canonical && Number.isSafeInteger(client.ping_us) && client.ping_us >= 0, 'client-status')
    return
  }
  const c = connections.at(-1)
  const modern = row.protocol >= 764
  check(c.intention === 2 && c.protocol === row.protocol, 'login-handshake')
  check(c.states.join() === (modern ? 'login,configuration,play' : 'login,play'), 'server-states')
  check(c.login === (modern ? 'login' : 'play') && c.playerJoin === 'play' && c.offlineProfile === true, 'server-events')
  check(c.settings === (modern ? 'configuration' : 'play'), 'client-settings')
  check((c.registryPackets > 0) === modern && c.loginAck === modern && c.configurationAck === modern, 'configuration')
  check(client.kind === 'join' && client.joined === true && client.joins === 1 &&
    client.configurations === Number(modern) && client.entity === 71, 'client-play')
  check(client.disconnected === auto && c.kick === auto, 'disconnect')
  check(c.threshold === (row.protocol === 5 ? null : 256) &&
    client.compression === c.threshold && c.loginThreshold === c.threshold, 'compression')
  check(c.sentFrames === client.frames_in && c.receivedFrames === client.frames_out &&
    c.decodedBytes === client.decoded_bytes, 'frame-counters')
  check(client.teleports === 1 && c.positionMatched === true && client.position?.join() === '11.25,71,-3.25' &&
    client.rotation?.join() === '24,-6', 'position-reply')
  const count = auto ? 2 : 1
  check(c.echoes.length === count && c.challenges === count && client.keepalives === count, 'keepalive-count')
  function validWidth (width) {
    if (row.protocol === 5) return width === 4
    if (row.protocol >= 340) return width === 8
    return width >= 1 && width <= 5
  }
  check(c.echoes.every(item => item.exact === true && Number.isInteger(item.width) && validWidth(item.width) &&
    Number.isInteger(item.gapUs) && item.gapUs > 0 &&
    Number.isInteger(item.latencyMs) && item.latencyMs >= 0), 'keepalive-reply')
}

function summary (rows) {
  const tests = rows.flatMap(r => r.tests)
  const joins = tests.filter(r => r.mode !== 'status' && r.ok)
  const peers = joins.map(r => r.connections.at(-1))
  return {
    labels: rows.length, protocols: new Set(rows.map(r => r.protocol)).size,
    listeners: tests.length, connections: tests.reduce((n, t) => n + t.connections.length, 0),
    passed: tests.filter(r => r.ok).length, failed: tests.filter(r => !r.ok).length,
    status: tests.filter(t => t.ok && t.mode === 'status').length,
    negotiated: joins.filter(t => t.mode === 'auto-disconnect').length,
    play: joins.length, configured: peers.filter(c => c.configurationAck).length,
    compressionNegotiated: peers.filter(c => c.threshold != null).length,
    compressedSessions: peers.filter(c => c.compressedFrames > 0).length,
    compressedFrames: peers.reduce((n, c) => n + c.compressedFrames, 0),
    positions: peers.filter(c => c.positionMatched).length,
    exactKeepalives: peers.reduce((n, c) => n + c.echoes.filter(k => k.exact).length, 0),
    closed: tests.filter(t => t.closed && !t.forced).length
  }
}

module.exports = { host, profile, modes, catalogue, select, options, command, validate, summary }
