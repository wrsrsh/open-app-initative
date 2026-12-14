'use strict'

const assert = require('node:assert/strict')
const { rounds, modes, gapMs } = require('./fixture.cjs')

const ids = [5, 47, 764, 775, 778]
const phase = cycle => cycle < 0 ? 'warmup' : 'measured'

function rotate (list, cycle) {
  const index = (cycle % list.length + list.length) % list.length
  return list.slice(index).concat(list.slice(0, index))
}

function numeric (value, minimum = 0) {
  assert.ok(Number.isSafeInteger(value) && value >= minimum, 'Expected a valid count or timing')
}

function validate (sample, row) {
  const { client, mode, metrics, peer } = sample
  assert.ok(modes.includes(mode))
  assert.equal(client.ok, true)
  assert.equal(client.protocol, row.protocol)
  for (const field of ['wallUs', 'peakKiB', 'launchToAcceptUs', 'socketUs', 'listenUs']) numeric(metrics[field], 1)
  numeric(peer.port, 1)
  assert.equal(peer.packets['handshaking<set_protocol'], 1)
  if (mode === 'status') {
    assert.equal(client.kind, 'status')
    assert.equal(client.version, row.version)
    assert.equal(client.players, 0)
    assert.equal(client.capacity, 1)
    assert.equal(client.mapped, true)
    assert.equal(peer.packets['status<ping'], 1)
    assert.equal(peer.packets['status>ping'], 1)
    assert.deepEqual(peer.phases, ['handshaking', 'status'])
    assert.equal(metrics.pingUs, client.ping_us)
    assert.equal(metrics.sessionUs, undefined)
    numeric(metrics.pingUs, 1)
    numeric(metrics.acceptToInfoUs, 1)
    numeric(metrics.acceptToPongUs, metrics.acceptToInfoUs)
    return
  }
  const modern = row.protocol >= 764
  assert.deepEqual(peer.phases, ['handshaking', 'login', ...(modern ? ['configuration'] : []), 'play'])
  numeric(metrics.acceptToHelloUs, 1)
  numeric(metrics.fixtureHelloToWriteUs)
  numeric(metrics.acceptToJoinWriteUs, metrics.acceptToHelloUs)
  if (modern) {
    numeric(metrics.configurationUs, 1)
    numeric(metrics.successToAckUs, 1)
  } else assert.equal(metrics.configurationUs, undefined)
  assert.equal(client.kind, 'join')
  assert.equal(client.joined, true)
  assert.equal(client.joins, 1)
  assert.equal(client.entity, 71)
  assert.equal(client.disconnected, mode === 'soak')
  assert.equal(client.configurations, Number(modern))
  assert.equal(client.compression, row.protocol === 5 ? null : 16)
  assert.equal(client.teleports, rounds(mode))
  assert.equal(client.keepalives, rounds(mode))
  assert.equal(client.frames_in, peer.sent)
  assert.equal(client.frames_out, peer.received)
  assert.equal(client.decoded_bytes, peer.decodedBytes)
  assert.equal(metrics.sessionUs, client.session_us)
  assert.equal(metrics.pingUs, undefined)
  numeric(metrics.sessionUs, 1)
  numeric(metrics.wallUs - metrics.sessionUs)
  if (rounds(mode)) {
    assert.equal(peer.packets['play<keep_alive'], rounds(mode))
    assert.equal(peer.packets[row.protocol < 107 ? 'play<position_look' : 'play<teleport_confirm'], rounds(mode))
    assert.deepEqual([...client.position, ...client.rotation], peer.pose)
    assert.equal(peer.pairUs.length, rounds(mode))
    for (const t of peer.pairUs) numeric(t, 1)
    assert.equal(metrics.firstPairUs, peer.pairUs[0])
  }
  if (mode === 'soak') {
    numeric(metrics.fixtureWaitUs, (rounds(mode) - 1) * (gapMs - 2) * 1000)
    assert.ok(metrics.sessionUs > metrics.fixtureWaitUs)
  }
}

function distribution (numbers) {
  assert.ok(numbers.length > 0)
  for (const n of numbers) numeric(n)
  const sorted = [...numbers].sort((a, b) => a - b)
  const quantile = p => sorted[Math.ceil(p * sorted.length / 100) - 1]
  return {
    n: sorted.length, min: sorted[0], p50: quantile(50), p95: quantile(95),
    p99: quantile(99), max: sorted.at(-1)
  }
}

function stats (samples) {
  const fields = Object.keys(samples[0].metrics)
  return Object.fromEntries(fields.map(field => [field, distribution(samples.map(s => s.metrics[field]))]))
}

function summarize (report) {
  const { warmups, measured } = report.plan
  const total = warmups + measured
  assert.equal(report.controls.length, total)
  assert.equal(report.protocols.length, total * ids.length)
  const buckets = new Map()
  for (let cycle = -warmups; cycle < measured; cycle++) {
    const i = cycle + warmups
    const control = report.controls[i]
    assert.equal(control.ok, true)
    assert.equal(control.cycle, cycle)
    assert.equal(control.phase, phase(cycle))
    numeric(control.metrics.peakKiB, 1)
    numeric(control.metrics.wallUs, 1)
    const rows = report.protocols.slice(i * ids.length, (i + 1) * ids.length)
    assert.deepEqual(rows.map(p => p.protocol), rotate(ids, cycle))
    for (const row of rows) {
      assert.equal(row.cycle, cycle)
      assert.equal(row.phase, phase(cycle))
      assert.deepEqual(row.tests.map(t => t.mode), rotate(modes, cycle))
      for (const test of row.tests) {
        assert.equal(test.ok, true)
        validate(test, row)
        if (cycle < 0) continue
        const key = row.protocol + '/' + test.mode
        if (!buckets.has(key)) buckets.set(key, [])
        buckets.get(key).push(test)
      }
    }
  }
  const groups = []
  for (const protocol of ids) {
    for (const mode of modes) {
      const samples = buckets.get(protocol + '/' + mode)
      assert.equal(samples.length, measured)
      const metrics = stats(samples)
      if (mode === 'soak') {
        // The first pair is its own metric. Later pairs share a connection.
        metrics.laterPairsUs = distribution(samples.flatMap(s => s.peer.pairUs.slice(1)))
      }
      groups.push({ protocol, mode, metrics })
    }
  }
  return {
    method: 'Nearest rank ceil(p*n), by protocol and mode. No dropped measurements.',
    measuredSessions: measured * ids.length * modes.length,
    warmupSessions: warmups * ids.length * modes.length,
    help: stats(report.controls.filter(c => c.cycle >= 0)), groups
  }
}

module.exports = { distribution, phase, ids, rotate, summarize, validate }
