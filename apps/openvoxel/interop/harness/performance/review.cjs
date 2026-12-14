'use strict'

const assert = require('node:assert/strict')
const { readFileSync } = require('node:fs')
const { gapMs, modes, pairs } = require('./fixture.cjs')
const { ids, summarize } = require('./stats.cjs')

function review (report) {
  assert.ok(['performance-smoke', 'loopback-performance'].includes(report.kind))
  const smoke = report.kind === 'performance-smoke'
  assert.equal(report.host, '127.0.0.1')
  assert.match(report.binary.sha256, /^[a-f0-9]{64}$/)
  assert.match(report.timer.sha256, /^[a-f0-9]{64}$/)
  assert.deepEqual(report.plan, { ids, modes, gapMs, pairs, warmups: smoke ? 1 : 4, measured: smoke ? 2 : 40 })
  const times = [report.started, report.warmupStarted, report.measurementStarted, report.finished].map(Date.parse)
  assert.ok(times.every((t, i) => Number.isFinite(t) && (!i || times[i - 1] < t)))
  const summary = summarize(report)
  assert.deepEqual(summary, report.summary, 'Summary disagrees with verified samples')
  return summary
}

function format (report) {
  const summary = review(report)
  const lines = ['protocol\toperation\tmetric\tn\tmin\tp50\tp95\tp99\tmax']
  function add (id, mode, metrics) {
    for (const [metric, d] of Object.entries(metrics)) {
      lines.push([id, mode, metric, d.n, d.min, d.p50, d.p95, d.p99, d.max].join('\t'))
    }
  }
  add('-', 'help', summary.help)
  for (const group of summary.groups) add(group.protocol, group.mode, group.metrics)
  return lines.join('\n') + '\n'
}

if (require.main === module) {
  assert.equal(process.argv.length, 3, 'node review.cjs REPORT.json')
  process.stdout.write(format(JSON.parse(readFileSync(process.argv[2], 'utf8'))))
}
module.exports = { review, format }
