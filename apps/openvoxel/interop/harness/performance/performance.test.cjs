'use strict'

const test = require('node:test')
const assert = require('node:assert/strict')
const { readFileSync } = require('node:fs')
const { distribution, phase, rotate, ids, validate } = require('./stats.cjs')
const { modes } = require('./fixture.cjs')
const { processStats } = require('./run.cjs')
const { review, format } = require('./review.cjs')

test('nearest rank retains maximum and does not discard a tail sample', () => {
  const original = Array.from({ length: 40 }, (_, i) => i + 1).reverse()
  original[0] = 9000
  assert.deepEqual(distribution(original), { n: 40, min: 1, p50: 20, p95: 38, p99: 9000, max: 9000 })
  assert.equal(original[0], 9000)
  assert.throws(() => distribution([]))
  assert.throws(() => distribution([1, undefined]))
  assert.throws(() => distribution([2, -1]))
})

test('each protocol and mode takes each order slot equally often after warmup', () => {
  assert.equal(phase(-1), 'warmup')
  assert.equal(phase(0), 'measured')
  for (const list of [ids, modes]) {
    assert.deepEqual(rotate(list, -1), [list.at(-1), ...list.slice(0, -1)])
    for (const index of list.keys()) {
      const slots = Array.from({ length: 40 }, (_, i) => rotate(list, i)[index])
      for (const item of list) assert.equal(slots.filter(value => item === value).length, 40 / list.length)
    }
  }
})

test('GNU time results require one clean exit and a nonzero RSS', () => {
  assert.equal(processStats('peak=2048 exit=0\n'), 2048)
  for (const line of ['peak=0 exit=0\n', 'peak=42 exit=1\n', 'extra\npeak=42 exit=0\n', '']) {
    assert.throws(() => processStats(line))
  }
})

test('status and session measurements cannot be substituted', () => {
  const row = { version: '1.7.10', protocol: 5 }
  const sample = {
    mode: 'status',
    client: { ok: true, kind: 'status', ...row, players: 0, capacity: 1, mapped: true, ping_us: 50 },
    peer: { port: 55000, phases: ['handshaking', 'status'],
      packets: { 'handshaking<set_protocol': 1, 'status<ping': 1, 'status>ping': 1 } },
    metrics: { pingUs: 50, acceptToInfoUs: 100, acceptToPongUs: 200, socketUs: 260,
      listenUs: 10, wallUs: 1700, peakKiB: 2048, launchToAcceptUs: 900 }
  }
  validate(sample, row)
  assert.throws(() => validate({ ...sample, mode: 'join' }, row))
  assert.throws(() => validate({ ...sample, metrics: { ...sample.metrics, sessionUs: 50 } }, row))
  assert.throws(() => validate({ ...sample, client: { ...sample.client, ping_us: 1 } }, row))
})

test('replay checks warmup, counts, pose, raw session timings and stored summaries',
  { skip: !process.env.PERF_REPORT }, () => {
    const text = readFileSync(process.env.PERF_REPORT, 'utf8')
    const report = JSON.parse(text)
    assert.match(format(report), /778\tsoak\tlaterPairsUs\t/)
    for (const mutate of [
      r => { r.protocols[0].tests[0].ok = false },
      r => r.protocols.pop(),
      r => r.controls.pop(),
      r => { r.summary.groups[0].metrics.pingUs.p95++ },
      r => { r.protocols.at(-1).tests.find(t => t.mode === 'soak').peer.pose[0]++ },
      r => { r.protocols.at(-1).tests.find(t => t.mode === 'join').client.session_us++ },
      r => { r.protocols[0].tests.find(t => t.mode === 'keepalive').client.frames_out++ }
    ]) {
      const changed = JSON.parse(text)
      mutate(changed)
      assert.throws(() => review(changed))
    }
  })
