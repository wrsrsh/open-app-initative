'use strict'

// Locate slow sessions in the peer's own timing windows. The client clock
// starts elsewhere and ends before the peer can confirm the final reply.
const assert = require('node:assert/strict')
const { createHash } = require('node:crypto')
const { readFileSync } = require('node:fs')
const { describe, verify } = require('./cold.cjs')
const { ids } = require('./stats.cjs')

function windows (metrics, protocol, mode) {
  const m = metrics
  const phases = {
    hello: m.acceptToHelloUs,
    prepareSuccess: m.fixtureHelloToWriteUs
  }
  if (protocol >= 764) {
    phases.acknowledgement = m.successToAckUs
    phases.configuration = m.configurationUs
  } else {
    assert.equal(m.successToAckUs, undefined)
    assert.equal(m.configurationUs, undefined)
  }
  // These intervals share endpoints in fixture.cjs. The remainder stops
  // immediately before writing the entry packet, before any control pairs.
  const elapsed = Object.values(phases).reduce((sum, value) => sum + value, 0)
  phases.prepareEntry = m.acceptToJoinWriteUs - elapsed
  assert.ok(phases.prepareEntry >= 0, 'Inconsistent pre-entry durations')
  const values = { beforeEntry: m.acceptToJoinWriteUs, ...phases }
  if (mode === 'keepalive') values.firstPair = m.firstPairUs
  else assert.equal(m.firstPairUs, undefined)
  return values
}

function review (report, pins) {
  for (const pin of [pins.baseline, pins.candidate]) assert.match(pin, /^[0-9a-f]{64}$/)
  assert.notEqual(pins.baseline, pins.candidate)
  const { groups } = verify(report, pins)
  const results = []
  for (const protocol of ids) {
    const rows = report.protocols.filter(r => r.protocol === protocol && r.cycle >= 0)
    for (const mode of ['join', 'keepalive']) {
      const group = groups.find(g => g.protocol === protocol && g.mode === mode)
      for (const build of ['baseline', 'candidate']) {
        const samples = rows.map(row => row.tests.find(t => t.mode === mode && t.build === build).metrics)
        const times = samples.map(m => windows(m, protocol, mode))
        const intervals = {}
        for (const name of Object.keys(times[0])) {
          const values = times.map(t => t[name])
          const timing = describe(values)
          if (name === 'firstPair') assert.deepEqual(timing, group[build].firstPairUs)
          const slow = values.filter((us, i) => samples[i].sessionUs > 2000 && us > 1000).length
          intervals[name] = { ...timing, over1msInSessionsOver2ms: slow }
        }
        results.push({ protocol, mode, build, sessionUs: group[build].duration, intervalsUs: intervals })
      }
    }
  }
  return { kind: report.kind, hashes: pins, reverse: report.reverse, results }
}

if (require.main === module) {
  const args = process.argv.slice(2)
  assert.equal(args.length, 3, 'node windows.cjs BASELINE_SHA256 CANDIDATE_SHA256 COLD.json')
  const [baseline, candidate, path] = args
  const bytes = readFileSync(path)
  const reportSHA256 = createHash('sha256').update(bytes).digest('hex')
  const summary = review(JSON.parse(bytes.toString('utf8')), { baseline, candidate })
  process.stdout.write(JSON.stringify({ reportSHA256, ...summary }, null, 2) + '\n')
}

module.exports = { windows, review }
