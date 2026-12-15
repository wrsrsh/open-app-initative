'use strict'

// Independent, paced client checks. The existing peer supplies all packet codecs.
const assert = require('node:assert/strict')
const { spawn } = require('node:child_process')
const { createHash } = require('node:crypto')
const { once } = require('node:events')
const { readFileSync, realpathSync, writeFileSync } = require('node:fs')
const { createServer } = require('node:net')
const { setTimeout: wait } = require('node:timers/promises')
const { parseArgs } = require('node:util')
const { rows, prepare, Link } = require('../stress/link.cjs')
const { host, serve } = require('../stress/flow.cjs')
const { validate } = require('../stress/run.cjs')
const { progress, sample, resources } = require('./checks.cjs')
const { binding } = require('./sockets.cjs')

const protocols = [4, 47, 340, 764, 769, 777, 778]
const dependencies = {
  'minecraft-protocol': '1.68.0', 'minecraft-data': '3.120.0',
  protodef: '1.19.0', 'prismarine-nbt': '2.8.0'
}

function plans (id, smoke) {
  const load = smoke
    ? { rounds: 41, interval: 25, timeout: 8000, sampleMs: 100 }
    : { rounds: 2101, interval: 100, timeout: 250000, sampleMs: 1000 }
  const cases = [{ id, name: 'soak', ...load }]
  if (id === 47 || id === 778) {
    cases.push(
      { id, name: 'cut-play', error: 'UnexpectedEof', rounds: 0, timeout: 4000 },
      { id, name: 'stall-play', error: 'TimedOut', rounds: 0, timeout: 1800 }
    )
  }
  return cases
}

function confirm (test, row) {
  const { plan, trace, ms, peer, code } = test
  assert.equal(test.signal, null)
  if (plan.error) {
    assert.equal(code, 1)
    assert.equal(trace.terminal.kind, plan.error)
    assert.equal(trace.events, 1)
    if (plan.error === 'TimedOut') {
      assert.equal(peer.partialBytesAtMs.length, 2)
      assert.ok(ms >= plan.timeout - 100 && ms <= plan.timeout + 500, 'absolute deadline')
      assert.ok(ms - peer.partialBytesAtMs[1] < plan.timeout - 150, 'deadline was restarted')
    } else {
      assert.ok(ms < plan.timeout, 'truncated frame must fail before timeout')
    }
    return
  }
  validate({ peer, code, client: trace.terminal }, plan, row, plan.rounds)
  assert.equal(trace.events, 2 * plan.rounds + (plan.id >= 764 ? 4 : 2))
  assert.ok(trace.maxDeliveryGapUs < 5000000, 'stream delivery gap exceeded five seconds')
  const span = trace.times.at(-1)[1] - trace.times[0][1]
  assert.ok(span >= 0.95 * (plan.rounds - 1) * plan.interval * 1000, 'progress was not live')
  assert.ok(ms < plan.timeout)
  test.resources = resources(test.samples)
}

async function exercise (binary, row, plan) {
  const peer = {}
  const samples = []
  const test = { plan, peer, samples, ok: false }
  const server = createServer()
  let child, socket, sampling, timer
  let stop
  const failed = new Promise((resolve, reject) => { stop = reject })
  const ready = once(server, 'listening')
  server.listen(0, host)
  await ready
  peer.port = server.address().port
  const start = performance.now()
  const now = () => Math.round((performance.now() - start) * 1000)
  const capture = () => {
    try {
      samples.push(sample(child.pid, now))
    } catch (error) {
      stop(error)
    }
  }
  // Sample until the last response has arrived, before the final disconnect.
  class MonitoredLink extends Link {
    async fragmented (frame) {
      if (this.log.packets['play>kick_disconnect']) {
        clearInterval(sampling)
        capture()
      }
      await super.fragmented(frame)
    }
  }
  const visit = async () => {
    const [client] = await once(server, 'connection')
    socket = client
    server.close()
    assert.equal(socket.localAddress, host)
    assert.equal(socket.remoteAddress, host)
    socket.on('error', stop)
    socket.setTimeout(6000, () => stop(new Error('peer inactivity')))
    if (plan.sampleMs) {
      capture()
      sampling = setInterval(capture, plan.sampleMs)
    }
    const link = new MonitoredLink(socket, row, peer)
    await serve(link, plan, plan.rounds, plan.interval)
    if (plan.name === 'stall-play') {
      // Two partial writes test a shared session deadline, even while data arrives.
      const control = link.packet('keep_alive', { keepAliveId: plan.id === 47 ? 65537 : 65537n })
      const { prefix } = require('../stress/link.cjs')
      const { wrap } = require('../schema-wire.cjs')
      const frame = prefix(wrap(control, link.threshold))
      assert.ok(frame.length > 2)
      peer.partialBytesAtMs = []
      for (let i = 0; i < 2; i++) {
        await wait(500)
        await link.write(frame.subarray(i, i + 1))
        peer.partialBytesAtMs.push(Math.round(now() / 1000))
      }
    }
    assert.ok((await link.input.next()).done, 'unexpected trailing client packet')
    test.peerEofUs = now()
  }

  try {
    timer = setTimeout(() => stop(new Error('session watchdog')), plan.timeout + 3000)
    const peerTask = visit()
    child = spawn(binary, [
      'join', host + ':' + peer.port, '--protocol', String(plan.id),
      '--timeout-ms', String(plan.timeout), '--until', 'disconnect', '--stream'
    ], { stdio: ['ignore', 'pipe', 'pipe'] })
    child.stderr.on('data', () => stop(new Error('unexpected CLI stderr')))
    const result = await Promise.race([failed, Promise.all([
      once(child, 'close'), progress(child.stdout, plan, now), peerTask
    ])])
    const [[code, signal], trace] = result
    Object.assign(test, { code, signal, trace, ms: Math.round(now() / 1000) })
    assert.ok(test.peerEofUs > 0)
    confirm(test, row)
    test.ok = true
  } catch (error) {
    test.failure = error.message.slice(0, 400)
  } finally {
    clearInterval(sampling)
    clearTimeout(timer)
    socket?.destroy()
    if (server.listening) server.close()
    if (child && child.exitCode === null && child.signalCode === null) child.kill('SIGKILL')
  }
  return test
}

async function main () {
  const text = { type: 'string' }
  const { values: opts } = parseArgs({ options: {
    client: text, schemas: text, report: text, sha256: text, smoke: { type: 'boolean' }
  } })
  assert.equal(process.platform, 'linux')
  assert.equal(host, '127.0.0.1')
  assert.ok(opts.client && opts.schemas && opts.report && /^[a-f0-9]{64}$/.test(opts.sha256),
    'Expected --client PATH --sha256 DIGEST --schemas DIR --report NEW.json [--smoke]')
  const binary = realpathSync(opts.client)
  const fingerprint = () => createHash('sha256').update(readFileSync(binary)).digest('hex')
  assert.equal(fingerprint(), opts.sha256, 'unexpected client digest')
  for (const [name, version] of Object.entries(dependencies)) {
    assert.equal(require(name + '/package.json').version, version)
  }
  const selected = rows().filter(r => protocols.includes(r.protocol))
  assert.deepEqual(selected.map(row => row.protocol), protocols)
  const prepared = selected.map(r => prepare(r, opts.schemas))
  const report = {
    schema: 1, synthetic: true, mode: opts.smoke ? 'smoke' : 'paced',
    sha256: opts.sha256, node: process.version, dependencies, codecs: selected,
    started: new Date().toISOString()
  }
  const cases = prepared.flatMap(row => plans(row.protocol, opts.smoke).map(plan => ({ row, plan })))
  report.tests = await Promise.all(cases.map(async ({ row, plan }) => {
    const test = await exercise(binary, row, plan)
    console.error(plan.id, plan.name, test.ok ? 'ok' : test.failure, test.ms, 'ms')
    return test
  }))
  report.listenerSHA256 = binding(report.tests.map(t => t.peer.port))
  for (const test of report.tests) delete test.peer.port
  report.finished = new Date().toISOString()
  report.passed = report.tests.filter(t => t.ok).length
  report.total = report.tests.length
  assert.equal(fingerprint(), opts.sha256, 'client binary changed during run')
  writeFileSync(opts.report, JSON.stringify(report) + '\n', { mode: 0o600, flag: 'wx' })
  console.error(report.passed + '/' + report.total, 'checks passed')
  if (report.passed !== report.total) process.exitCode = 1
}

if (require.main === module) {
  main().catch(error => {
    console.error(error.stack)
    process.exitCode = 2
  })
}

module.exports = { plans, confirm }
