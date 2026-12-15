'use strict'

const { isDeepStrictEqual } = require('node:util')
const { check } = require('./safe.cjs')

const failures = {
  'cut-login': 'UnexpectedEof',
  'cut-play': 'UnexpectedEof',
  'bad-reason': 'InvalidData',
  'stall-play': 'TimedOut',
  'short-join': 'InvalidData'
}
const long = new Map([[5, 2300], [775, 2300], [778, 3600]])
const failureIDs = [5, 47, 340, 764, 775, 778]
const columns = ['frames_in', 'frames_out', 'decoded_bytes', 'joins', 'configurations', 'keepalives', 'teleports']

function plans (protocol, suite) {
  if (suite === 'smoke' && !long.has(protocol)) return []
  const rows = [{ mode: 'soak', rounds: suite === 'smoke' ? 4 : 6 }]
  if (suite === 'all' ? failureIDs.includes(protocol) : protocol === 775) {
    for (const [mode, category] of Object.entries(failures)) {
      if (suite === 'smoke' && mode === 'short-join') continue
      rows.push({ mode, category, rounds: 0 })
    }
  }
  if (suite === 'all' && long.has(protocol)) rows.push({ mode: 'soak', rounds: long.get(protocol) })
  return rows
}

// Account for one decimal or three significant digits in scientific notation.
// The JSON observer still has to report the unrounded value.
function verifyRate (text, value) {
  if (value === null) return check(text === 'n/a', 'zero-duration-rate')
  const exp = value >= 1e9 || (value > 0 && value < 0.05)
  const pattern = exp ? /^\d\.\d\de-?\d+$/ : /^\d+\.\d$/
  check(pattern.test(text), 'rate-format')
  const unit = exp ? 10 ** (Math.floor(Math.log10(value)) - 2) : 0.1
  check(Math.abs(Number(text) - value) <= unit * 0.5000001, 'rounded-rate')
}

function measurement (row, prev, projection, line) {
  const elapsed = row.session_us - prev.session_us
  const interval = projection.interval
  check(Number.isSafeInteger(row.session_us) && elapsed >= 0 && interval.elapsed_us === elapsed, 'interval-clock')
  for (const key of columns) {
    const delta = row[key] - prev[key]
    check(Number.isSafeInteger(row[key]) && delta >= 0 &&
      projection.totals[key] === row[key] && interval.delta[key] === delta, 'counter-delta')
  }

  const { frames_in: frames, decoded_bytes: bytes } = interval.delta
  check(interval.decoded_bytes_per_incoming_frame === (frames ? bytes / frames : null), 'mean-frame-size')
  const phase = row.disconnected ? 'disconnected' : row.joined ? 'play' : 'configuration'
  const seconds = Math.floor(row.session_us / 1e6) + '.' + String(row.session_us % 1e6).padStart(6, '0')
  const threshold = row.compression == null ? '' : ' compression=' + row.compression + 'B'
  const prefix = [
    'LINK p=' + row.protocol + ' entry=' + row.joins + ' #' + row.sequence + ' phase=' + phase,
    't=' + seconds + 's event=' + row.event + ' final=' + row.final + ' dt=' + elapsed + 'us' + threshold,
    'frames=' + row.frames_in + '/' + row.frames_out + ' keepalives=' + row.keepalives +
      ' positions=' + row.teleports + ' configs=' + row.configurations
  ].join(' | ') + ' | '
  check(line.startsWith(prefix), 'monitor-state')
  const rates = line.slice(prefix.length).match(/^RX\/s=(\S+) TX\/s=(\S+) decoded_B\/s=(\S+)$/)
  check(rates, 'monitor-fields')
  const fields = ['incoming_frames_per_second', 'outgoing_frames_per_second', 'decoded_bytes_per_second']
  for (const [i, key] of fields.entries()) {
    const exact = elapsed === 0 ? null : interval.delta[columns[i]] * 1e6 / elapsed
    check(interval[key] === exact, 'observer-rate')
    verifyRate(rates[i + 1], exact)
  }
}

function lines (value) {
  check(value.endsWith('\n'), 'unterminated-output')
  return value.slice(0, -1).split('\n')
}

function verify (protocol, plan, peer, source, monitor, observer) {
  const status = plan.category ? 1 : 0
  for (const program of [source, monitor, observer]) {
    check(program.code === status && !program.err, 'program-exit')
  }
  const input = lines(source.out)
  const display = lines(monitor.out)
  const analysis = lines(observer.out)
  const early = ['cut-login', 'short-join'].includes(plan.mode)
  const pairs = protocol >= 764 ? 2 : 1
  const expected = plan.category ? (early ? 1 : 2) : 2 * (plan.rounds + pairs)
  check(input.length === expected && display.length === expected && analysis.length === expected, 'row-count')
  let prev = Object.fromEntries([...columns, 'session_us'].map(k => [k, 0]))
  let posed = false
  for (const [i, line] of input.entries()) {
    const row = JSON.parse(line)
    const a = JSON.parse(analysis[i])
    const last = i === expected - 1
    check(a.analysis_version === 1 && a.line === i + 1, 'analysis-header')
    check(display[i].length < 512 && !display[i].includes('\x1b'), 'unsafe-display')
    if (last && plan.category) {
      check(row.ok === false && row.kind === plan.category && typeof row.error === 'string' &&
        row.error.length > 0 && row.final === undefined && row.sequence === undefined, 'failure-shape')
      const category = plan.category
      check(isDeepStrictEqual(a, { analysis_version: 1, line: i + 1, kind: 'upstream_error', category }), 'error-projection')
      check(display[i] === 'SOURCE ERROR category=' + category + (i ? ' after=#' + i : ''), 'error-display')
      continue
    }
    check(row.ok === true && row.kind === 'join' && row.protocol === protocol && row.schema_version === 1 &&
      row.sequence === i + 1 && row.final === last && row.disconnected === last, 'session-shape')
    check(['join', 'configuration', 'position', 'keepalive', 'disconnect'].includes(row.event) &&
      (i || row.event === 'join') && (!last || row.event === 'disconnect'), 'session-event')
    for (const field of ['protocol', 'event', 'sequence', 'final', 'disconnected', 'joined']) {
      check(row[field] === a[field], 'analysis-state')
    }
    check(a.kind === 'join' && a.compression_threshold === row.compression, 'analysis-compression')
    if (row.event === 'configuration' || row.event === 'join') posed = false
    if (row.event === 'position') posed = true
    const pose = posed ? { position: row.position, rotation: row.rotation } : null
    check(isDeepStrictEqual(a.last_pose, pose), 'pose-after-entry')
    measurement(row, prev, a, display[i])
    prev = row
  }
  if (!plan.category) {
    check(peer.positions === plan.rounds && peer.echoes === plan.rounds &&
      prev.keepalives === peer.echoes && prev.teleports === peer.positions, 'peer-echo-count')
    check(prev.frames_in === peer.sent && prev.frames_out === peer.received &&
      prev.decoded_bytes === peer.decodedBytes, 'peer-counters')
    check(prev.joins === pairs && prev.configurations === (protocol >= 764 ? 2 : 0), 'entry-count')
  }
  // The report projects only counts, controlled labels and the ephemeral port.
  return {
    ok: true, mode: plan.mode, rounds: plan.rounds, events: expected,
    expected: plan.category ?? 'disconnect',
    afterEntryFailure: Boolean(plan.category && !early),
    peer: { port: peer.port }
  }
}

function summary (protocols) {
  const rows = protocols.flatMap(row => row.tests)
  const sum = key => rows.reduce((n, t) => n + (t[key] || 0), 0)
  return {
    protocols: protocols.length, sessions: rows.length,
    passed: rows.filter(r => r.ok).length, events: sum('events'),
    positions: sum('rounds'), keepalives: sum('rounds'),
    expectedFailures: rows.filter(r => r.ok && r.expected !== 'disconnect').length,
    afterEntryFailures: sum('afterEntryFailure'),
    ...(rows.some(t => t.columns) && {
      columnSessions: rows.filter(t => t.columns).length,
      columnDeltas: rows.reduce((n, t) => n + (t.columns?.changes ?? 0), 0),
      columnAdditions: rows.reduce((n, t) => n + (t.columns?.added ?? 0), 0),
      columnRemovals: rows.reduce((n, t) => n + (t.columns?.removed ?? 0), 0)
    })
  }
}

module.exports = { plans, lines, measurement, verifyRate, verify, summary }
