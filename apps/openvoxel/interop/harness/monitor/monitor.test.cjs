'use strict'

const test = require('node:test')
const assert = require('node:assert/strict')
const { spawnSync } = require('node:child_process')
const { join } = require('node:path')
const { options } = require('./run.cjs')
const { pinned, sha256, inventory } = require('./integrity.cjs')
const { verifyRate, plans, summary, measurement, verify } = require('./checks.cjs')
const { reason } = require('./safe.cjs')
const pins = require('./pins.json')

const counters = {
  frames_in: 3, frames_out: 4, decoded_bytes: 120, joins: 1,
  configurations: 1, keepalives: 0, teleports: 0
}
const zero = Object.fromEntries([...Object.keys(counters), 'session_us'].map(k => [k, 0]))
const first = {
  ...counters, ok: true, kind: 'join', joined: true, disconnected: false,
  compression: 9, protocol: 775, sequence: 1, event: 'join', schema_version: 1,
  session_us: 200000, final: false, position: [0, 0, 0], rotation: [0, 0]
}
const observed = {
  analysis_version: 1, line: 1, kind: 'join', joined: true, disconnected: false,
  protocol: 775, sequence: 1, event: 'join', final: false, last_pose: null,
  compression_threshold: 9, totals: counters,
  interval: {
    elapsed_us: 200000, delta: counters, incoming_frames_per_second: 15,
    outgoing_frames_per_second: 20, decoded_bytes_per_second: 600,
    decoded_bytes_per_incoming_frame: 40
  }
}
const display = 'LINK p=775 entry=1 #1 phase=play | t=0.200000s event=join final=false dt=200000us compression=9B' +
  ' | frames=3/4 keepalives=0 positions=0 configs=1 | RX/s=15.0 TX/s=20.0 decoded_B/s=600.0'

function interrupted () {
  const pair = (a, b) => ({ code: 1, out: JSON.stringify(a) + '\n' + JSON.stringify(b) + '\n', err: '' })
  return [
    775, { mode: 'stall-play', rounds: 0, category: 'TimedOut' }, { port: 40001 },
    pair(first, { ok: false, kind: 'TimedOut', error: 'PRIVATE\n\u001b[2J' }),
    { code: 1, out: display + '\nSOURCE ERROR category=TimedOut after=#1\n', err: '' },
    pair(observed, { line: 2, analysis_version: 1, kind: 'upstream_error', category: 'TimedOut' })
  ]
}

test('smoke and all have exact scenario and long-session counts', () => {
  const ids = [5, 47, 340, 764, 775, 778, ...Array.from({ length: 47 }, (_, i) => 100 + i)]
  for (const [suite, count, negative, pairs] of [['smoke', 7, 4, 12], ['all', 86, 30, 8518]]) {
    const cases = ids.flatMap(p => plans(p, suite))
    assert.equal(cases.length, count)
    assert.equal(cases.filter(p => p.category).length, negative)
    assert.equal(cases.reduce((n, p) => n + p.rounds, 0), pairs)
  }
})

test('fixed loopback options reject addresses, duplicate flags and unknown modes', () => {
  const base = ['--client', 'a', '--monitor', 'b', '--observer', 'c', '--report', 'out', '--schemas', 'cache']
  assert.equal(options(base).suite, 'smoke')
  assert.throws(() => options([...base, '--host', '127.0.0.1']))
  assert.throws(() => options([...base, '--port', '10000']))
  assert.throws(() => options([...base, '--client', 'd']), /duplicate-flag/)
  assert.throws(() => options([...base, '--suite', 'forever']), /invalid-suite/)
  assert.throws(() => options(['--report', 'out']), /missing-option/)
})

test('committed peers and schema manifest match the approved digests', () => {
  for (const [file, expected] of Object.entries(pins.sources)) {
    pinned(sha256(join(__dirname, '..', file)), expected, 'changed-source')
  }
  const sources = require('../schema-sources.json')
  assert.deepEqual(sources.map(s => s.protocol), [4, 108, 485, 776, 777, 778])
  assert.equal(new Set(sources.map(s => s.sha256)).size, 6)
})

test('missing, shortened and substituted digests cannot pass', () => {
  const actual = sha256(__filename)
  for (const expected of [undefined, '', '0'.repeat(64), actual + '\n', actual.slice(1), actual.toUpperCase()]) {
    assert.throws(() => pinned(actual, expected, 'changed-file'), /changed-file/)
  }
  assert.equal(inventory(__dirname).modules, inventory(__dirname).modules)
})

test('the CLI never prints unknown flags or private paths on setup failure', () => {
  for (const args of [['--PRIVATE'], ['--client', 'PRIVATE', '--report', 'PRIVATE']]) {
    const child = spawnSync(process.execPath, [join(__dirname, 'run.cjs'), ...args], { encoding: 'utf8' })
    assert.equal(child.status, 2)
    assert.equal(child.stdout, '')
    assert.doesNotMatch(child.stderr, /PRIVATE|node:|\.cjs:/)
    assert.match(child.stderr, /setup failed/)
  }
})

test('check numerics, elapsed time and precision including idle windows', () => {
  measurement(first, zero, observed, display)
  for (const [text, value] of [['n/a', null], ['0.0', 0], ['5.4', 5.444], ['2.30e9', 2.301e9], ['1.23e-4', 0.000123]]) {
    verifyRate(text, value)
  }
  for (const [text, value] of [['0.0', null], ['NaN', 0], ['0.2', 0.251], ['9.0', 90], ['1.21e9', 1.3e9]]) {
    assert.throws(() => verifyRate(text, value))
  }
  assert.throws(() => measurement(first, zero, observed, display.replace('15.0', '14.9')), /rounded-rate/)
  assert.throws(() => measurement(first, zero, observed, display.replace('3/4', '4/4')), /monitor-state/)
  assert.throws(() => measurement(first, { ...zero, frames_in: 1 }, observed, display), /counter-delta/)
  const malformed = structuredClone(observed)
  malformed.interval.decoded_bytes_per_incoming_frame = 0
  assert.throws(() => measurement(first, zero, malformed, display), /mean-frame-size/)
})

test('a legitimate source failure has a public category but no message or private fields', () => {
  const result = verify(...interrupted())
  assert.equal(result.afterEntryFailure, true)
  assert.equal(result.expected, 'TimedOut')
  assert.equal(result.events, 2)
  assert.doesNotMatch(JSON.stringify(result), /PRIVATE|position|session_us|error/)
  const report = summary([{ tests: [result] }])
  assert.equal(report.expectedFailures, 1)
  assert.equal(report.afterEntryFailures, 1)
  assert.equal(reason(new Error('PRIVATE session text')), 'unexpected-error')
})

test('reject lost records, fake successful exits and unsafe source error projections', () => {
  const modifications = [
    rows => { rows[4].out = display + '\n' },
    rows => { rows[4].code = 0 },
    rows => { rows[4].out = rows[4].out.replace('TimedOut', 'PRIVATE') },
    rows => { rows[4].err = 'PRIVATE' },
    rows => { rows[5].out = rows[5].out.replace('"category"', '"error":"PRIVATE","category"') },
    rows => { rows[5].out = rows[5].out.replace('"last_pose":null', '"last_pose":{"position":[0,0,0]}') },
    rows => { rows[3].out = rows[3].out.replace('"sequence":1', '"sequence":-1') },
    rows => { rows[3].out = rows[3].out.replace('"ok":false', '"ok":false,"final":true') },
    rows => { rows[3].out = 'PRIVATE\nPRIVATE\n' }
  ]
  for (const modify of modifications) {
    const rows = interrupted()
    modify(rows)
    assert.throws(() => verify(...rows), error => !reason(error).includes('PRIVATE'))
  }
})

test('column tracker requires a separate executable pin and compares exact sets', () => {
  const { verifyColumns } = require('./columns.cjs')
  const base = ['--client', 'a', '--monitor', 'b', '--observer', 'c', '--report', 'out', '--schemas', 'cache']
  assert.throws(() => options([...base, '--columns', 'bin']), /column-binary/)
  assert.throws(() => options([...base, '--columns-sha256', pins.client]), /column-binary/)
  assert.equal(options([...base, '--columns', 'bin', '--columns-sha256', pins.client]).columns, 'bin')
  const ndjson = list => list.map(item => JSON.stringify(item)).join('\n') + '\n'
  const source = ndjson(['join', 'position', 'position', 'disconnect'].map((event, i) => ({
    ok: true, sequence: i + 1, event, position: [i === 1 ? -0.5 : 0, 10, 0], rotation: [0, 0]
  })))
  const expected = [
    { kind: 'column_delta', sequence: 2, add: [[-3, -2, 2, 3]], remove: [] },
    { kind: 'column_delta', sequence: 3, add: [[2, -2, 3, 3]], remove: [[-3, -2, -2, 3]] },
    { kind: 'column_delta', sequence: 4, add: [], remove: [[-2, -2, 3, 3]] },
    { kind: 'column_summary', protocol: 5, radius: 2, events: 4, positions: 2, changes: 3, added: 30, removed: 30 }
  ]
  const target = (id, n) => ({ pose: [n === 0 ? -0.5 : 0, 10, 0, 0, 0] })
  const verify = (list, data = source) => verifyColumns(5, { rounds: 2 }, data,
    { code: 0, err: '', out: ndjson(list) }, target)
  assert.throws(() => verify(expected, source.replace('-0.5', '-0.75')), /column-peer-pose/)
  assert.deepEqual(verify(expected), { changes: 3, added: 30, removed: 30 })
  for (const alter of [
    list => list.pop(),
    list => list.push(list[3]),
    list => { list[0].sequence++ },
    list => { list[1].remove[0][1]++ },
    list => { list[1].add[0][2] += 1000000 },
    list => list[1].add.push(list[1].add[0]),
    list => { list[2].remove = [] },
    list => { list[3].added++ }
  ]) {
    const copy = structuredClone(expected)
    alter(copy)
    assert.throws(() => verify(copy))
  }
  const failed = { code: 1, err: 'Column tracking failed. Check the disconnect stream and output.\n', out: '' }
  const failure = program => verifyColumns(5, { category: 'InvalidData' }, '{"ok":false}\n', program)
  assert.deepEqual(failure(failed), { changes: 0, added: 0, removed: 0 })
  assert.throws(() => failure({ ...failed, code: 0 }))
  assert.throws(() => failure({ ...failed, out: ndjson([expected[3]]) }))
})
