'use strict'

const test = require('node:test')
const assert = require('node:assert/strict')
const { readFileSync } = require('node:fs')
const { compare } = require('./compare.cjs')
const { distribution } = require('./stats.cjs')

const hashes = { baseline: 'a'.repeat(64), candidate: 'b'.repeat(64) }

test('a partial or single-build comparison fails before reading observations', () => {
  assert.throws(() => compare(hashes, []), /eight full runs/)
  assert.throws(() => compare({ ...hashes, candidate: hashes.baseline }, Array(8)), /distinct builds/)
})

test('pooling retains all measured sessions, help controls and later pairs, excluding warmups',
  { skip: !process.env.PERF_FULL_REPORT }, () => {
    // Reuse one full fixture with distinct timestamps to isolate the pooling arithmetic.
    const input = readFileSync(process.env.PERF_FULL_REPORT, 'utf8')
    const reports = [...'ABBABAAB'].map((build, i) => {
      const report = JSON.parse(input)
      report.binary.sha256 = build === 'A' ? hashes.baseline : hashes.candidate
      for (const key of ['started', 'warmupStarted', 'measurementStarted', 'finished']) {
        report[key] = new Date(Date.parse(report[key]) + i * 300000).toISOString()
      }
      return report
    })
    const result = compare(hashes, reports)
    assert.deepEqual(result.baseline, result.candidate)
    const measured = reports[0].protocols.filter(row => row.phase === 'measured')
    const rss = measured.flatMap(row => row.tests.map(t => t.metrics.peakKiB))
    const { measuredSessions, groups, help, peakKiB } = result.baseline
    assert.equal(measuredSessions, 3200)
    assert.equal(help.wallUs.n, 160)
    assert.equal(groups.length, 20)
    assert.deepEqual(peakKiB, distribution([...rss, ...rss, ...rss, ...rss]))
    for (const { mode, metrics } of groups) {
      assert.equal(metrics.peakKiB.n, 160)
      if (mode === 'soak') assert.equal(metrics.laterPairsUs.n, 3680)
    }
    for (const mutate of [
      r => { r.binary.sha256 = hashes.baseline },
      r => { r.started = reports[0].started },
      r => { r.endEnvironment.kernel += '-changed' },
      r => { r.timer.sha256 = hashes.candidate },
      r => { r.dependencies.protodef = 'changed' },
      r => { r.protocols[0].source = 'changed' },
      r => { r.summary.measuredSessions-- },
      r => { r.protocols.at(-1).tests[0].ok = false }
    ]) {
      const altered = [...reports]
      altered[1] = structuredClone(reports[1])
      mutate(altered[1])
      assert.throws(() => compare(hashes, altered))
    }
  })
