'use strict'

const test = require('node:test')
const assert = require('node:assert/strict')
const { readFileSync } = require('node:fs')
const { describe } = require('./cold.cjs')
const { review, windows } = require('./windows.cjs')

test('pre-entry durations share endpoints and omit absent stages', () => {
  const early = { acceptToHelloUs: 200, fixtureHelloToWriteUs: 100, acceptToJoinWriteUs: 320 }
  assert.deepEqual(windows(early, 47, 'join'), {
    beforeEntry: 320, hello: 200, prepareSuccess: 100, prepareEntry: 20
  })
  const later = { ...early, successToAckUs: 200, configurationUs: 450, acceptToJoinWriteUs: 1000, firstPairUs: 90 }
  assert.deepEqual(windows(later, 764, 'keepalive'), {
    beforeEntry: 1000, hello: 200, prepareSuccess: 100, acknowledgement: 200,
    configuration: 450, prepareEntry: 50, firstPair: 90
  })
  assert.throws(() => windows(later, 47, 'keepalive'))
  assert.throws(() => windows(later, 778, 'join'))
  assert.throws(() => windows({ ...later, acceptToJoinWriteUs: 949 }, 778, 'keepalive'))
})

test('cold replay verifies both pins and receipts before reporting any window', { skip: !process.env.COLD_SMOKE }, () => {
  const report = JSON.parse(readFileSync(process.env.COLD_SMOKE, 'utf8'))
  const pins = report.hashes
  const { results } = review(report, pins)
  assert.equal(results.length, 20)
  for (const row of results) {
    assert.equal(row.sessionUs.n, 2)
    assert.equal(row.intervalsUs.beforeEntry.n, 2)
    assert.equal('firstPair' in row.intervalsUs, row.mode === 'keepalive')
    assert.equal('configuration' in row.intervalsUs, row.protocol >= 764)
  }
  assert.throws(() => review(report, { ...pins, baseline: pins.candidate }))
  assert.throws(() => review(report, { baseline: pins.candidate, candidate: pins.baseline }))
  const altered = structuredClone(report)
  altered.protocols.at(-1).tests.find(t => t.mode === 'keepalive').peer.received++
  assert.throws(() => review(altered, pins))
  const row = report.protocols.find(r => r.cycle === 0 && r.protocol === 778)
  const sample = row.tests.find(t => t.mode === 'keepalive')
  sample.metrics.configurationUs = sample.metrics.acceptToJoinWriteUs
  assert.throws(() => review(report, pins), /Inconsistent pre-entry durations/)
})

test('window counts require both thresholds to be exceeded on the same observation', { skip: !process.env.COLD_SMOKE }, () => {
  const report = JSON.parse(readFileSync(process.env.COLD_SMOKE, 'utf8'))
  const rows = report.protocols.filter(r => r.protocol === 47 && r.cycle >= 0)
  const tests = rows.map(r => r.tests.find(t => t.mode === 'join' && t.build === 'baseline'))
  const group = report.summary.groups.find(g => g.protocol === 47 && g.mode === 'join')
  for (const [i, t] of tests.entries()) {
    t.metrics.sessionUs = t.client.session_us = 2000 + i
    t.metrics.wallUs = Math.max(t.metrics.wallUs, 3000)
    t.metrics.acceptToHelloUs = 1001 - i
    t.metrics.fixtureHelloToWriteUs = 10
    t.metrics.acceptToJoinWriteUs = 1050
  }
  group.baseline.duration = describe([2000, 2001])
  function counts () {
    const { results } = review(report, report.hashes)
    const row = results.find(r => r.protocol === 47 && r.mode === 'join' && r.build === 'baseline')
    return row.intervalsUs.hello.over1msInSessionsOver2ms
  }
  assert.equal(counts(), 0)
  tests[1].metrics.acceptToHelloUs++
  assert.equal(counts(), 1)
})
