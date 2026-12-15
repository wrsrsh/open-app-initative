'use strict'

const test = require('node:test')
const assert = require('node:assert/strict')
const { readFileSync } = require('node:fs')
const { order, describe, verify } = require('./cold.cjs')

test('each adjacent pair reverses after a cycle, including reversed runs', () => {
  for (let slot = 0; slot < 7; slot++) {
    const first = order(0, slot, false)
    assert.deepEqual([...first].sort(), ['baseline', 'candidate'])
    assert.deepEqual(first, order(1, slot, true))
    assert.deepEqual([...first].reverse(), order(0, slot, true))
    const visits = Array.from({ length: 1500 }, (_, i) => order(i, slot, false)[0])
    assert.equal(visits.filter(name => name === 'candidate').length, 750)
  }
})

test('cold tails use inclusive samples and strict exceedance counts', () => {
  const data = Array(1484).fill(500).concat(Array(14).fill(2000), 8000, 8001)
  assert.deepEqual(describe(data), {
    n: 1500, min: 500, p50: 500, p95: 500, p99: 2000, max: 8001, above2ms: 2, above8ms: 1
  })
})

test('replay checks pins, adjacent order, peer counters and summary', { skip: !process.env.COLD_SMOKE }, () => {
  const report = JSON.parse(readFileSync(process.env.COLD_SMOKE, 'utf8'))
  assert.equal(report.kind, 'paired-cold-smoke')
  const { hashes } = report
  const summary = verify(report, hashes)
  assert.equal(summary.measuredPerBuild, 30)
  assert.equal(summary.groups.length, 15)
  assert.equal(summary.controlsUs.candidate.n, 2)
  assert.equal(summary.groups[0].baseline.duration.n, 2)
  assert.throws(() => verify(report, { ...hashes, baseline: hashes.candidate }))
  for (const alter of [
    r => { r.reverse = !r.reverse },
    r => { r.controls[1].metrics.wallUs = 0 },
    r => r.protocols.pop(),
    r => r.protocols[0].tests.reverse(),
    r => { r.protocols.at(-1).tests.find(t => t.mode === 'join').client.frames_in++ },
    r => { r.protocols.at(-1).tests.find(t => t.mode === 'status').client.ping_us++ },
    r => { r.summary.groups[0].candidate.duration.p99-- }
  ]) {
    const copy = structuredClone(report)
    alter(copy)
    assert.throws(() => verify(copy, hashes))
  }
})
