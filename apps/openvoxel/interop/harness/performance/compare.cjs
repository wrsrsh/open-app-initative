'use strict'

// Replay every full report first. Pool measured observations, never per-run quantiles.
const assert = require('node:assert/strict')
const { readFileSync } = require('node:fs')
const { review } = require('./review.cjs')
const { distribution, summarize } = require('./stats.cjs')

const order = ['baseline', 'candidate', 'candidate', 'baseline', 'candidate', 'baseline', 'baseline', 'candidate']

function environment ({ sharedVM, cpu, arch, kernel }) {
  assert.equal(typeof sharedVM, 'boolean')
  for (const label of [cpu, arch, kernel]) assert.ok(typeof label === 'string' && label.length)
  return { sharedVM, cpu, arch, kernel }
}

function pool (reports) {
  const plan = { ...reports[0].plan, warmups: 0, measured: 0 }
  const protocols = []
  const controls = []
  for (const report of reports) {
    // Each 40-cycle run ends on a full rotation of both the modes and IDs.
    for (const row of report.protocols) {
      if (row.cycle >= 0) protocols.push({ ...row, cycle: plan.measured + row.cycle })
    }
    for (const row of report.controls) {
      if (row.cycle >= 0) controls.push({ ...row, cycle: plan.measured + row.cycle })
    }
    plan.measured += report.plan.measured
  }
  const { measuredSessions, help, groups } = summarize({ plan, controls, protocols })
  const peakKiB = distribution(protocols.flatMap(row => row.tests.map(t => t.metrics.peakKiB)))
  return { measuredSessions, help, groups, peakKiB }
}

function compare (hashes, reports) {
  assert.equal(reports.length, order.length, 'Expected eight full runs')
  assert.notEqual(hashes.baseline, hashes.candidate, 'Expected distinct builds')
  const first = reports[0]
  const machine = environment(first.startEnvironment)
  const codecs = new Map()
  const builds = { baseline: [], candidate: [] }
  for (const [i, report] of reports.entries()) {
    const build = order[i]
    assert.equal(report.kind, 'loopback-performance')
    assert.equal(report.binary.sha256, hashes[build], 'Unexpected build or order')
    review(report)
    if (i) assert.ok(Date.parse(report.started) >= Date.parse(reports[i - 1].finished), 'Overlapping runs')
    assert.deepEqual(environment(report.startEnvironment), machine)
    assert.deepEqual(environment(report.endEnvironment), machine)
    assert.equal(report.node, first.node)
    assert.deepEqual(report.dependencies, first.dependencies)
    assert.deepEqual(report.timer, first.timer)
    assert.equal(report.timer.peak, '%M')
    for (const { protocol, version, source, codecIsRelease, sha256 } of report.protocols) {
      const codec = { protocol, version, source, codecIsRelease, sha256 }
      if (protocol === 778) assert.match(sha256, /^[a-f0-9]{64}$/)
      else assert.equal(codecIsRelease, true)
      if (!codecs.has(protocol)) codecs.set(protocol, codec)
      assert.deepEqual(codec, codecs.get(protocol), 'Changed peer codec')
    }
    builds[build].push(report)
  }
  return {
    kind: 'loopback-session-comparison', hashes, order, machine, node: first.node,
    dependencies: first.dependencies, timer: first.timer, plan: first.plan, codecs: [...codecs.values()],
    runs: reports.map(r => ({ started: r.started, finished: r.finished, sha256: r.binary.sha256 })),
    baseline: pool(builds.baseline), candidate: pool(builds.candidate)
  }
}

if (require.main === module) {
  const [baseline, candidate, ...paths] = process.argv.slice(2)
  assert.equal(paths.length, order.length, 'node compare.cjs BASELINE_SHA256 CANDIDATE_SHA256 RUN1.json ... RUN8.json')
  const reports = paths.map(p => JSON.parse(readFileSync(p, 'utf8')))
  process.stdout.write(JSON.stringify(compare({ baseline, candidate }, reports), null, 2) + '\n')
}

module.exports = { compare }
