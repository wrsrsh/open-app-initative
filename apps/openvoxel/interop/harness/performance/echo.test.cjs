'use strict'

const assert = require('node:assert/strict')
const { readFileSync } = require('node:fs')
const test = require('node:test')
const { order, verify } = require('./echo.cjs')

test('both halves of each quartet are pairs, with balanced slot counts', () => {
  for (const reverse of [false, true]) {
    const counts = [0, 0, 0, 0]
    for (let i = -50; i < 5000; i++) {
      const row = order(i, reverse)
      assert.deepEqual(row, order(i + 1, !reverse))
      assert.deepEqual(row.slice(0, 2).sort(), ['baseline', 'candidate'])
      assert.deepEqual(row.slice(2), row.slice(0, 2).reverse())
      if (i >= 0) row.forEach((build, j) => { if (build === 'baseline') counts[j]++ })
    }
    assert.deepEqual(counts, [2500, 2500, 2500, 2500])
  }
})

test('review rejects a reused warmup, mismatched receipts, order, pins and statistics',
  { skip: !process.env.ECHO_SMOKE }, () => {
    const report = JSON.parse(readFileSync(process.env.ECHO_SMOKE, 'utf8'))
    const { hashes } = report
    assert.equal(report.kind, 'paired-echo-smoke')
    const summary = verify(report, hashes)
    assert.equal(summary.baseline.session.n, 4)
    assert.equal(summary.candidate.firstPair.n, 4)
    assert.throws(() => verify(report, { ...hashes, baseline: hashes.candidate }))
    assert.throws(() => verify(report, { baseline: hashes.candidate, candidate: hashes.baseline }))
    assert.throws(() => verify(report, { ...hashes, candidate: 'bad pin' }))
    for (const corrupt of [
      r => { r.host = 'localhost' },
      r => { r.reverse = !r.reverse },
      r => { r.kind = 'paired-echo' },
      r => { r.protocols[0].protocol = -1 },
      r => { r.protocols[0].tests[4] = r.protocols[0].tests[0] },
      r => { r.protocols[0].tests.at(-1).slot = 0 },
      r => { r.protocols[0].tests.at(-1).mode = 'join' },
      r => { r.protocols[0].tests.at(-1).peer.packets['play<keep_alive']++ },
      r => { r.protocols[0].tests.at(-1).client.session_us++ },
      r => { r.protocols[0].tests.at(-1).metrics.firstPairUs++ },
      r => { r.protocols[0].tests.pop() },
      r => { r.summaryUs.baseline.session.p99++ }
    ]) {
      const broken = structuredClone(report)
      corrupt(broken)
      assert.throws(() => verify(broken, hashes))
    }
    const warm = report.protocols[0].tests[0]
    warm.metrics.wallUs = Math.max(warm.metrics.wallUs, 9999999)
    warm.metrics.sessionUs = warm.client.session_us = 9999999
    assert.deepEqual(verify(report, hashes), summary)
  })
