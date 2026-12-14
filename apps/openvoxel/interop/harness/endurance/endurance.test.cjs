'use strict'

const assert = require('node:assert/strict')
const { test } = require('node:test')
const { expected, progress, resources } = require('./checks.cjs')
const { plans, confirm } = require('./run.cjs')

function rows (id, rounds) {
  return Array.from(expected(id, rounds), (doc, i) => ({
    ...doc, sequence: i + 1, session_us: 2 * i, frames_in: i + 3, frames_out: i + 4,
    decoded_bytes: 100 * i
  }))
}

function read (plan, events, newline = true) {
  const text = events.map(row => JSON.stringify(row)).join('\n') + (newline ? '\n' : '')
  let us = 0
  const chunks = [text.slice(0, 2), text.slice(2, 300), text.slice(300)].map(s => Buffer.from(s))
  return progress(chunks, plan, () => ++us)
}

test('plans fix concurrency, duration, protocol selection and pacing', () => {
  for (const smoke of [false, true]) {
    const tests = [4, 47, 340, 764, 769, 777, 778].flatMap(id => plans(id, smoke))
    assert.equal(tests.length, 11)
    assert.equal(tests.filter(p => !p.error).length, 7)
    for (const p of tests) {
      assert.ok(p.timeout > 0 && p.timeout <= 300000)
      if (!p.error) {
        const duration = (p.rounds - 1) * p.interval
        assert.equal(duration, smoke ? 1000 : 210000)
        assert.ok(duration < p.timeout)
      }
    }
  }
})

test('configuration clears the previous pose before a relative position', async () => {
  const plan = { id: 778, rounds: 8 }
  const events = rows(plan.id, plan.rounds)
  assert.equal(events.length, 20)
  const i = events.findIndex(row => row.event === 'configuration')
  assert.equal(events[i].joined, false)
  assert.equal(events[i].entity, null)
  assert.deepEqual(events[i].position, [0, 0, 0])
  assert.equal(events[i + 1].entity, 72)
  assert.deepEqual(events[i + 2].rotation, [5, 1.25])
  assert.equal(events[i + 2].keepalives, 5)
  const result = await read(plan, events)
  assert.equal(result.terminal.event, 'disconnect')
  assert.equal(result.events, 20)
  assert.equal(result.maxDeliveryGapUs, 1)
  assert.equal(result.p95DeliveryGapUs, 1)
})

test('broken continuity, coordinates, counters and final markers are rejected', async () => {
  const plan = { id: 47, rounds: 8 }
  const events = rows(plan.id, plan.rounds)
  const result = await read(plan, events)
  assert.equal(result.events, 18)
  for (const change of [
    { sequence: 2 }, { session_us: 0 }, { frames_in: 0 }, { decoded_bytes: 0 },
    { position: [4, 5, 6] }, { rotation: [33, 33] }, { keepalives: 55 }, { final: true }
  ]) {
    const altered = [...events]
    altered[3] = { ...altered[3], ...change }
    await assert.rejects(read(plan, altered))
  }
  await assert.rejects(read(plan, events.slice(0, -1)))
  await assert.rejects(read(plan, [...events, events.at(-1)]))
  await assert.rejects(read(plan, events, false))
})

test('truncation and deadline require a prior progress record and no false success', async () => {
  for (const plan of plans(778, false).slice(1)) {
    const events = [...rows(778, 0), { ok: false, kind: plan.error, error: 'expected' }]
    const trace = await read(plan, events)
    const result = { plan, trace, code: 1, signal: null, ms: 1800, peer: { partialBytesAtMs: [550, 1050] } }
    confirm(result)
    assert.throws(() => confirm({ ...result, code: 0 }))
    await assert.rejects(read(plan, events.slice(1)))
    await assert.rejects(read(plan, [...events, events[0]]))
    await assert.rejects(read(plan, [events[0], { ...events[1], final: true }]))
    if (plan.error === 'TimedOut') {
      assert.throws(() => confirm({ ...result, ms: 2850 }))
      assert.throws(() => confirm({ ...result, ms: 200 }))
    }
  }
})

test('memory windows and CPU totals retain rises and transient peaks', () => {
  const samples = [100, 105, 103, 107, 155, 180, 166, 153, 110, 120, 114, 112].map((n, i) => ({
    wallUs: 1000 + 100000 * i, cpuUs: 500 + 1000 * i, rssKiB: n, hwmKiB: 200, anonymousKiB: 64
  }))
  const summary = resources(samples)
  assert.equal(summary.windowSamples, 3)
  assert.equal(summary.earlyMedianRssKiB, 103)
  assert.equal(summary.lateMedianRssKiB, 114)
  assert.equal(summary.deltaRssKiB, 11)
  assert.equal(summary.peakSampledRssKiB, 180)
  assert.equal(summary.peakReportedHwmKiB, 200)
  assert.equal(summary.sampledCpuPct, 1)
  assert.equal(summary.peakIntervalCpuPct, 1)
  assert.throws(() => resources(samples.slice(0, 2)))
  assert.throws(() => resources([...samples, samples[0]]))
})
