'use strict'

const assert = require('node:assert/strict')
const { createHash } = require('node:crypto')
const { readFileSync } = require('node:fs')
const { target } = require('../stress/flow.cjs')

function * expected (id, rounds) {
  const modern = id >= 764
  const again = Math.floor(rounds / 2) | 1
  let joins = 1
  let configurations = Number(modern)
  let teleports = 0
  let keepalives = 0
  let pose = [0, 0, 0, 0, 0]
  function event (name) {
    const joined = name !== 'configuration'
    const done = name === 'disconnect'
    return {
      protocol: id, schema_version: 1, ok: true, kind: 'join',
      event: name, joined, joins, entity: joined ? 70 + joins : null,
      teleports, keepalives, configurations, final: done, disconnected: done,
      position: pose.slice(0, 3), rotation: pose.slice(3)
    }
  }
  yield event('join')
  if (!rounds) return
  for (let index = 0; index < rounds; index++) {
    if (modern && index === again) {
      configurations++
      pose = [0, 0, 0, 0, 0]
      yield event('configuration')
      joins++
      yield event('join')
    }
    pose = target(id, index, pose).pose
    teleports++
    yield event('position')
    keepalives++
    yield event('keepalive')
  }
  yield event('disconnect')
}

function percentile (values, ratio) {
  assert.ok(values.length)
  const sorted = [...values].sort((a, b) => a - b)
  return sorted[Math.ceil(sorted.length * ratio) - 1]
}

async function progress (stdout, plan, now) {
  const events = expected(plan.id, plan.rounds)
  const digest = createHash('sha256')
  const times = []
  let pending = ''
  let terminal = null
  let previous
  for await (const chunk of stdout) {
    digest.update(chunk)
    const lines = (pending + chunk.toString('utf8')).split('\n')
    pending = lines.pop()
    assert.ok(pending.length < 2048, 'unterminated progress line')
    for (const line of lines) {
      assert.equal(terminal, null, 'trailing output after final line')
      assert.ok(line.length < 2048)
      const row = JSON.parse(line)
      const next = events.next()
      if (next.done) {
        assert.ok(plan.error, 'extra event')
        assert.equal(row.ok, false)
        assert.equal(row.kind, plan.error)
        assert.equal(row.final, undefined)
        terminal = row
        continue
      }
      for (const [key, value] of Object.entries(next.value)) assert.deepEqual(row[key], value, key)
      assert.equal(row.sequence, times.length + 1)
      assert.ok(Number.isSafeInteger(row.session_us) && row.session_us >= (previous?.session_us ?? 0))
      for (const key of ['frames_in', 'frames_out', 'decoded_bytes']) {
        assert.ok(Number.isSafeInteger(row[key]) && row[key] >= (previous?.[key] ?? 0), key)
      }
      previous = row
      times.push([row.session_us, now()])
      if (row.final) terminal = row
    }
  }
  assert.equal(pending, '', 'missing newline')
  assert.ok(events.next().done && terminal, 'incomplete progress')
  const gaps = times.slice(1).map(([, us], index) => us - times[index][1])
  return {
    terminal, times, sha256: digest.digest('hex'), events: times.length,
    p95DeliveryGapUs: gaps.length ? percentile(gaps, 0.95) : null,
    maxDeliveryGapUs: gaps.length ? Math.max(...gaps) : null
  }
}

function sample (pid, now) {
  const proc = name => readFileSync('/proc/' + pid + '/' + name, 'utf8')
  const memory = proc('smaps_rollup')
  const status = proc('status')
  const kib = (text, key) => {
    const match = text.match(new RegExp('^' + key + ':\\s+(\\d+) kB$', 'm'))
    assert.ok(match, key + ' unavailable')
    return Number(match[1])
  }
  const [running, waiting] = proc('schedstat').trim().split(/\s+/).map(Number)
  assert.ok(Number.isSafeInteger(running) && running > 0 && Number.isSafeInteger(waiting))
  return {
    wallUs: now(), cpuUs: Math.round(running / 1000), runQueueUs: Math.round(waiting / 1000),
    rssKiB: kib(memory, 'Rss'), anonymousKiB: kib(memory, 'Anonymous'), hwmKiB: kib(status, 'VmHWM')
  }
}

function resources (samples) {
  assert.ok(samples.length >= 5, 'too few process samples')
  const first = samples[0]
  const last = samples.at(-1)
  const n = Math.floor(samples.length / 4)
  const median = rows => percentile(rows.map(s => s.rssKiB), 0.5)
  const early = median(samples.slice(0, n))
  const late = median(samples.slice(-n))
  const usage = []
  for (let i = 1; i < samples.length; i++) {
    const delta = samples[i].wallUs - samples[i - 1].wallUs
    const active = samples[i].cpuUs - samples[i - 1].cpuUs
    assert.ok(active >= 0 && delta > 0, 'process sample order')
    if (delta >= 50000) usage.push(100 * active / delta)
  }
  const peak = key => Math.max(...samples.map(row => row[key]))
  const pct = value => Number(value.toFixed(4))
  return {
    samples: samples.length, windowSamples: n, earlyMedianRssKiB: early,
    lateMedianRssKiB: late, deltaRssKiB: late - early,
    peakSampledRssKiB: peak('rssKiB'), peakReportedHwmKiB: peak('hwmKiB'),
    peakAnonymousKiB: peak('anonymousKiB'), cpuUsBeforeClose: last.cpuUs,
    sampledCpuPct: pct(100 * (last.cpuUs - first.cpuUs) / (last.wallUs - first.wallUs)),
    peakIntervalCpuPct: pct(Math.max(...usage))
  }
}

module.exports = { expected, progress, sample, resources }
