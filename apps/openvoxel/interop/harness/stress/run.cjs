'use strict'

const assert = require('node:assert/strict')
const { execFile } = require('node:child_process')
const { createHash } = require('node:crypto')
const { once } = require('node:events')
const { readFileSync, writeFileSync, realpathSync } = require('node:fs')
const { createServer } = require('node:net')
const { parseArgs } = require('node:util')
const { rows, prepare, Link } = require('./link.cjs')
const { serve, host, username } = require('./flow.cjs')

const cases = [
  { name: 'split-status', status: true },
  { name: 'soak' },
  { name: 'auth', error: 'PermissionDenied' },
  { name: 'cut-login', error: 'UnexpectedEof' },
  { name: 'cut-play', error: 'UnexpectedEof' },
  { name: 'wrong-pong', status: true, error: 'InvalidData', sample: true },
  { name: 'stall-login', error: 'TimedOut', sample: true },
  { name: 'stall-configuration', error: 'TimedOut', sample: true, min: 764 },
  { name: 'stall-play', error: 'TimedOut', sample: true },
  { name: 'trickle-status', status: true, error: 'TimedOut', sample: true },
  { name: 'encrypted-options', error: 'PermissionDenied', min: 778 },
  { name: 'config-transfer', error: 'RejectedTransfer', min: 766 },
  { name: 'decline-terms', error: 'InvalidData', min: 773 },
  { name: 'play-transfer', error: 'RejectedTransfer', min: 766, diagnostic: true },
  { name: 'empty-cookie', min: 766, diagnostic: true },
  { name: 'short-join', until: 'join', error: 'InvalidData', sample: true, diagnostic: true },
  { name: 'short-kick', error: 'InvalidData', sample: true, diagnostic: true },
  { name: 'bad-reason', error: 'InvalidData', sample: true, diagnostic: true },
  { name: 'bad-uuid', until: 'join', error: 'InvalidData', sample: true, diagnostic: true, max: 734 }
]

function plans (id, suite) {
  if (suite === 'soak') return cases.filter(p => p.name === 'soak')
  const sample = [4, 47, 340, 764, 775, 778].includes(id)
  return cases.filter(p =>
    (!p.sample || sample) && (!p.min || id >= p.min) && (!p.max || id <= p.max) &&
    (suite === 'all' || (suite === 'diagnostics' ? p.diagnostic : !p.diagnostic)))
}

function launch (binary, id, port, plan, timeout) {
  const op = plan.status ? 'status' : 'join'
  const args = [op, host + ':' + port, '--protocol', String(id), '--timeout-ms', String(timeout), '--json']
  if (!plan.status) args.push('--name', username, '--until', plan.until ?? 'disconnect')
  return new Promise((resolve, reject) => {
    const started = performance.now()
    execFile(binary, args, { timeout: timeout + 1000, killSignal: 'SIGKILL', maxBuffer: 65536 }, (err, stdout) => {
      try {
        if (err && (err.killed || err.code !== 1)) throw err
        const ms = Math.round(performance.now() - started)
        const client = JSON.parse(stdout)
        resolve({ ms, code: err?.code ?? 0, client })
      } catch (error) { reject(error) }
    })
  })
}

function validate (result, plan, row, rounds) {
  const { peer, client, code, timeout, ms } = result
  if (plan.error) {
    assert.equal(code, 1, 'CLI returned success for ' + plan.name)
    assert.equal(client.ok, false)
    if (plan.error === 'RejectedTransfer') {
      assert.ok(['PermissionDenied', 'InvalidData'].includes(client.kind))
      assert.match(client.error, /transfer/i)
    } else {
      assert.equal(client.kind, plan.error)
    }
    if (['auth', 'encrypted-options', 'play-transfer', 'config-transfer', 'decline-terms'].includes(plan.name)) {
      assert.equal(peer.refusalReplyBytes, 0)
    }
    if (plan.error === 'TimedOut') {
      assert.ok(ms >= timeout * 0.8 && ms <= timeout + 185, 'Deadline outside tolerance')
      if (plan.name === 'trickle-status') assert.ok(peer.writes >= 2 && peer.writes < 8)
    }
    return
  }
  assert.equal(code, 0, client.error)
  assert.equal(client.ok, true)
  assert.equal(client.protocol, row.protocol)
  assert.ok(peer.splitWrites >= 5)
  if (plan.status) {
    assert.equal(client.kind, 'status')
    assert.equal(client.version, row.version)
    assert.equal(client.players, 0)
    assert.equal(client.capacity, 1)
    return
  }
  if (plan.name === 'empty-cookie') {
    assert.equal(peer.emptyCookies, 2)
    assert.equal(client.kind, 'join')
    assert.equal(client.joined, true)
    assert.equal(client.disconnected, true)
    assert.equal(client.frames_out, peer.received)
    return
  }
  const modern = row.protocol >= 764
  assert.equal(client.kind, 'join')
  assert.equal(client.joined, true)
  assert.equal(client.disconnected, true)
  assert.equal(client.joins, modern ? 2 : 1)
  assert.equal(client.entity, modern ? 72 : 71)
  assert.equal(client.configurations, modern ? 2 : 0)
  assert.equal(client.frames_in, peer.sent)
  assert.equal(client.frames_out, peer.received)
  assert.equal(client.decoded_bytes, peer.decodedBytes)
  assert.equal(client.compression, row.protocol < 47 ? null : row.protocol % 2 ? 9 : 0)
  assert.equal(client.teleports, rounds)
  assert.equal(client.keepalives, rounds)
  assert.equal(peer.positions, rounds)
  assert.equal(peer.echoes, rounds)
  assert.ok(peer.combinedWrites >= rounds - 2)
  assert.deepEqual([...client.position, ...client.rotation], peer.finalPose)
}

async function runCase (binary, row, plan, rounds, interval) {
  const peer = {}
  const timeout = plan.error === 'TimedOut' ? 240 : plan.name === 'soak' ? 8000 + interval * rounds : 1800
  const result = { mode: plan.name, expected: plan.error ?? 'ok', timeout, ok: false, peer }
  const server = createServer()
  const done = Promise.withResolvers()
  let socket, timer, cli
  server.on('connection', incoming => {
    if (socket) {
      peer.extraConnection = true
      incoming.destroy()
      return done.reject(new Error('Unexpected additional connection'))
    }
    socket = incoming
    socket.on('error', done.reject)
    const observe = async () => {
      assert.equal(socket.remoteAddress, host)
      assert.equal(socket.localAddress, host)
      const closed = new Promise(resolve => socket.once('close', resolve))
      const link = new Link(socket, row, peer)
      await serve(link, plan, rounds, interval)
      await closed
      if (peer.bytesBeforeRefusal !== undefined) peer.refusalReplyBytes = socket.bytesRead - peer.bytesBeforeRefusal
    }
    observe().then(done.resolve, done.reject)
  })
  try {
    server.listen(0, host)
    await once(server, 'listening')
    const address = server.address()
    assert.equal(address.address, host)
    peer.port = address.port
    const limit = new Promise((resolve, reject) => {
      timer = setTimeout(() => reject(new Error('Outer safety deadline')), timeout + 1250)
    })
    cli = launch(binary, row.protocol, peer.port, plan, timeout)
      .then(value => Object.assign(result, value))
    await Promise.race([Promise.all([cli, done.promise]), limit])
    validate(result, plan, row, rounds)
    if (plan.name === 'soak') assert.ok(result.ms >= (rounds - 1) * interval * 0.96)
    result.ok = true
  } catch (error) {
    result.error = error.message.slice(0, 400)
  } finally {
    clearTimeout(timer)
    socket?.destroy()
    await new Promise(resolve => server.close(resolve))
    if (cli) await cli.catch(() => {})
    if (peer.extraConnection) {
      result.ok = false
      result.error = 'Unexpected additional connection'
    }
  }
  return result
}

function summary (tests) {
  const valid = tests.filter(t => t.ok && t.mode === 'soak')
  const timed = tests.filter(t => t.ok && t.expected === 'TimedOut').map(t => t.ms)
  const count = select => valid.reduce((sum, t) => sum + select(t), 0)
  const byCase = {}
  for (const test of tests) {
    const counts = byCase[test.mode] ??= { passed: 0, failed: 0 }
    counts[test.ok ? 'passed' : 'failed']++
  }
  return {
    byCase,
    successfulSoaks: {
      sessions: valid.length, playEchoes: count(t => t.peer.echoes),
      positions: count(t => t.peer.positions), playPongs: count(t => t.peer.pongs),
      entries: count(t => t.client.joins), configurations: count(t => t.client.configurations),
      framesIn: count(t => t.client.frames_in), framesOut: count(t => t.client.frames_out),
      decodedBytes: count(t => t.client.decoded_bytes),
      combinedWrites: count(t => t.peer.combinedWrites), splitWriteBoundaries: count(t => t.peer.splitWrites)
    },
    timeoutWallMs: timed.length ? { min: Math.min(...timed), max: Math.max(...timed) } : null
  }
}

async function main () {
  const text = { type: 'string' }
  const { values: opts } = parseArgs({ options: {
    client: text, report: text, schemas: text, rounds: text, protocol: text, suite: text, 'interval-ms': text
  } })
  assert.ok(opts.client && opts.report && opts.schemas,
    'node run.cjs --client PATH --schemas DIRECTORY --report NEW.json [--rounds 8-192] [--suite all|network|diagnostics|soak] [--protocol 5,47] [--interval-ms 0-100]')
  const rounds = Number(opts.rounds ?? 96)
  assert.ok(Number.isInteger(rounds) && rounds >= 8 && rounds <= 192)
  const suite = opts.suite ?? 'all'
  assert.ok(['all', 'network', 'diagnostics', 'soak'].includes(suite))
  const interval = Number(opts['interval-ms'] ?? 0)
  assert.ok(Number.isInteger(interval) && interval >= 0 && interval <= 100)
  assert.ok(!interval || suite === 'soak', '--interval-ms requires --suite soak')
  const ids = rows()
  const filter = opts.protocol?.split(',').map(Number)
  if (filter) assert.ok(filter.every(id => ids.some(r => r.protocol === id)), 'Unknown protocol')
  const selectedCount = ids.filter(row => !filter || filter.includes(row.protocol)).length
  assert.ok(selectedCount * rounds * interval <= 60000, 'Pacing exceeds the one-minute aggregate limit')
  const binary = realpathSync(opts.client)
  const fingerprint = () => createHash('sha256').update(readFileSync(binary)).digest('hex')
  const dependencies = {
    'minecraft-protocol': '1.68.0', 'minecraft-data': '3.120.0',
    protodef: '1.19.0', 'prismarine-nbt': '2.8.0'
  }
  for (const [name, version] of Object.entries(dependencies)) {
    assert.equal(require(name + '/package.json').version, version)
  }
  const report = {
    dependencies,
    kind: 'bounded-stress', host, suite, rounds, intervalMs: interval, node: process.version, started: new Date().toISOString(),
    binary: { sha256: fingerprint() }, protocols: []
  }
  for (const row of ids) {
    if (filter && !filter.includes(row.protocol)) continue
    const selected = plans(row.protocol, suite)
    if (!selected.length) continue
    const prepared = prepare(row, opts.schemas)
    const tests = []
    for (const p of selected) {
      const t = await runCase(binary, prepared, p, rounds, interval)
      tests.push(t)
      if (!t.ok) console.error(row.protocol, p.name, t.error)
    }
    report.protocols.push({ ...row, tests })
    console.error(row.protocol, tests.filter(t => t.ok).length + '/' + tests.length)
  }
  assert.ok(report.protocols.length > 0, 'No tests selected')
  assert.equal(fingerprint(), report.binary.sha256, 'Client binary changed during run')
  const tests = report.protocols.flatMap(row => row.tests)
  report.passed = tests.filter(t => t.ok).length
  report.total = tests.length
  report.summary = summary(tests)
  report.finished = new Date().toISOString()
  writeFileSync(opts.report, JSON.stringify(report, null, 2) + '\n', { mode: 0o600, flag: 'wx' })
  console.error(report.passed + '/' + report.total, 'checks passed')
  if (report.passed !== report.total) process.exitCode = 1
}

if (require.main === module) {
  main().catch(error => {
    console.error(error.message)
    process.exitCode = 2
  })
}
module.exports = { plans, validate, summary }
