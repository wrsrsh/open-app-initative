'use strict'

// Cross-check saved measurements without starting any processes or sockets.
const assert = require('node:assert/strict')
const { readFileSync } = require('node:fs')
const { resources } = require('./checks.cjs')
const { plans, confirm } = require('./run.cjs')

function audit (record) {
  assert.equal(record.synthetic, true)
  assert.equal(record.schema, 1)
  assert.match(record.sha256, /^[0-9a-f]{64}$/)
  assert.ok(['smoke', 'paced'].includes(record.mode))
  const ids = [4, 47, 340, 764, 769, 777, 778]
  assert.deepEqual(record.codecs.map(r => r.protocol), ids)
  assert.deepEqual(record.tests.map(t => t.plan), ids.flatMap(id => plans(id, record.mode === 'smoke')))
  assert.equal(record.total, record.tests.length)
  assert.equal(record.passed, record.total)
  const sessions = []
  const failures = []
  for (const test of record.tests) {
    assert.equal(test.ok, true)
    const { plan, trace, peer } = test
    const codec = record.codecs.find(r => r.protocol === plan.id)
    confirm({ ...test }, codec)
    assert.ok(Number.isSafeInteger(test.peerEofUs) && test.peerEofUs > 0)
    assert.ok(test.peerEofUs <= (test.ms + 1) * 1000)
    assert.match(trace.sha256, /^[0-9a-f]{64}$/)
    assert.equal(trace.times.length, trace.events)
    const gaps = []
    for (const [i, time] of trace.times.entries()) {
      assert.ok(time.length === 2 && time.every(n => Number.isSafeInteger(n) && n >= 0))
      if (i) {
        const prior = trace.times[i - 1]
        assert.ok(time[0] >= prior[0] && time[1] >= prior[1])
        gaps.push(time[1] - prior[1])
      }
    }
    if (plan.error) {
      failures.push({ id: plan.id, expected: plan.error, exit: test.code, ms: test.ms })
      continue
    }
    assert.equal(trace.terminal.session_us, trace.times.at(-1)[0])
    assert.equal(Math.max(...gaps), trace.maxDeliveryGapUs)
    assert.equal(gaps.sort((a, b) => a - b)[Math.ceil(gaps.length * 0.95) - 1], trace.p95DeliveryGapUs)
    assert.equal(peer.pongs, plan.id >= 755 ? Math.ceil(plan.rounds / 8) : 0)
    assert.deepEqual(resources(test.samples), test.resources)
    const span = test.samples.at(-1).wallUs - test.samples[0].wallUs
    assert.ok(span >= (plan.rounds - 1) * plan.interval * 950)
    assert.ok(test.samples.every(s => s.rssKiB > 0 && s.hwmKiB > 0 && s.anonymousKiB >= 0))
    sessions.push({
      id: plan.id, codec: codec.version, ms: test.ms, events: trace.events,
      positions: peer.positions, echoes: peer.echoes, pongs: peer.pongs,
      maxDeliveryGapUs: trace.maxDeliveryGapUs, p95DeliveryGapUs: trace.p95DeliveryGapUs,
      ...test.resources
    })
  }
  const totals = {}
  for (const key of ['events', 'positions', 'echoes', 'pongs']) {
    totals[key] = sessions.reduce((n, row) => n + row[key], 0)
  }
  return {
    sha256: record.sha256, mode: record.mode, passed: record.passed,
    totals, sessions, expectedFailures: failures
  }
}

if (require.main === module) {
  const { auditSockets, sha } = require('./sockets.cjs')
  const args = process.argv.slice(2)
  assert.ok([1, 3].includes(args.length), 'expected REPORT [TRACE CLIENT_SHA256]')
  const raw = readFileSync(args[0])
  const record = JSON.parse(raw)
  const result = audit(record)
  if (args.length === 3) {
    assert.equal(record.sha256, args[2], 'unexpected client digest')
    result.sockets = auditSockets(readFileSync(args[1]), record.listenerSHA256)
    result.reportSHA256 = sha(raw)
  }
  console.log(JSON.stringify(result, null, 2))
}

module.exports = { audit }
