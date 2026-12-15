'use strict'

const assert = require('node:assert/strict')
const { execFile } = require('node:child_process')
const { createHash } = require('node:crypto')
const { once } = require('node:events')
const { existsSync, readFileSync, realpathSync, writeFileSync } = require('node:fs')
const { createServer } = require('node:net')
const { parseArgs } = require('node:util')
const { rows, prepare } = require('../stress/link.cjs')
const { host, username } = require('../stress/flow.cjs')
const { visit, modes, now, pairs, gapMs } = require('./fixture.cjs')
const { phase, ids, rotate, summarize, validate } = require('./stats.cjs')

const timer = '/usr/bin/time'
const timeout = 4000
const dependencies = {
  'minecraft-protocol': '1.68.0', 'minecraft-data': '3.120.0',
  protodef: '1.19.0', 'prismarine-nbt': '2.8.0'
}

function processStats (stderr) {
  const match = /^peak=(\d+) exit=0\n$/.exec(stderr)
  assert.ok(match && Number(match[1]) > 0, 'Expected one successful GNU time peak RSS record')
  return Number(match[1])
}

function launch (binary, args, metrics) {
  return new Promise((resolve, reject) => {
    const started = now()
    execFile(timer, ['-f', 'peak=%M exit=%x', binary, ...args], {
      env: { LC_ALL: 'C' }, timeout: timeout + 1000, maxBuffer: 65536, killSignal: 'SIGKILL'
    }, (err, stdout, stderr) => {
      metrics.wallUs = now() - started
      try {
        if (err) throw err
        metrics.peakKiB = processStats(stderr)
        resolve(stdout)
      } catch (e) { reject(e) }
    })
  })
}

async function control (binary, cycle) {
  const metrics = {}
  const help = await launch(binary, ['--help'], metrics)
  assert.match(help, /voxel-link status /)
  assert.match(help, /voxel-link join /)
  return { ok: true, cycle, phase: phase(cycle), metrics }
}

async function measure (binary, row, mode) {
  const metrics = {}
  const peer = {}
  const sample = { mode, peer, metrics }
  const server = createServer()
  const done = Promise.withResolvers()
  let launched, socket, watchdog, client, duplicate
  server.on('connection', incoming => {
    const accepted = now()
    if (socket) {
      duplicate = true
      incoming.destroy()
      done.reject(new Error('Unexpected additional connection'))
      return
    }
    socket = incoming
    metrics.launchToAcceptUs = accepted - launched
    const closed = once(socket, 'close').then(() => { metrics.socketUs = now() - accepted })
    Promise.all([closed, visit(socket, row, sample, accepted)]).then(done.resolve, done.reject)
  })
  const listen = now()
  try {
    server.listen(0, host)
    await once(server, 'listening')
    metrics.listenUs = now() - listen
    server.on('error', done.reject)
    assert.equal(server.address().address, host)
    peer.port = server.address().port
    const args = [mode === 'status' ? 'status' : 'join', host + ':' + peer.port,
      '--json', '--protocol', String(row.protocol), '--timeout-ms', String(timeout)]
    if (mode !== 'status') args.push('--name', username, '--until', mode === 'soak' ? 'disconnect' : mode)
    const limit = new Promise((resolve, reject) => {
      watchdog = setTimeout(() => reject(new Error('Outer deadline elapsed')), timeout + 1200)
    })
    launched = now()
    client = launch(binary, args, metrics).then(text => {
      sample.client = JSON.parse(text)
      if (mode === 'status') metrics.pingUs = sample.client.ping_us
      else metrics.sessionUs = sample.client.session_us
    })
    await Promise.race([Promise.all([done.promise, client]), limit])
    validate(sample, row)
  } finally {
    clearTimeout(watchdog)
    socket?.destroy()
    await new Promise(resolve => server.close(resolve))
    if (client) await client.catch(() => {})
  }
  assert.ok(!duplicate)
  sample.ok = true
  return sample
}

function digest (path) {
  return createHash('sha256').update(readFileSync(path)).digest('hex')
}

function environment () {
  const cpu = readFileSync('/proc/cpuinfo', 'utf8').match(/^model name\s*:\s*(.+)$/m)?.[1]
  const load = readFileSync('/proc/loadavg', 'utf8').split(' ').slice(0, 3).map(Number)
  return { sharedVM: true, kernel: readFileSync('/proc/sys/kernel/osrelease', 'utf8').trim(), arch: process.arch, cpu, load }
}

async function main () {
  const text = { type: 'string' }
  const { values: opts } = parseArgs({ options: {
    client: text, schemas: text, report: text, smoke: { type: 'boolean' }
  } })
  assert.ok(opts.client && opts.report && opts.schemas, 'node run.cjs --client PATH --schemas DIRECTORY --report NEW.json [--smoke]')
  assert.equal(process.platform, 'linux')
  assert.equal(existsSync(opts.report), false, 'Report already exists')
  for (const [name, version] of Object.entries(dependencies)) {
    assert.equal(require(name + '/package.json').version, version)
  }
  const binary = realpathSync(opts.client)
  const started = now()
  const warmups = opts.smoke ? 1 : 4
  const measured = opts.smoke ? 2 : 40
  const report = {
    kind: opts.smoke ? 'performance-smoke' : 'loopback-performance',
    started: new Date().toISOString(), host, node: process.version, dependencies,
    binary: { sha256: digest(binary) }, timer: { path: timer, sha256: digest(timer), peak: '%M' },
    startEnvironment: environment(), plan: { ids, modes, warmups, measured, gapMs, pairs },
    controls: [], protocols: []
  }
  const metadata = rows().filter(r => ids.includes(r.protocol))
  assert.deepEqual(metadata.map(row => row.protocol), ids)
  const fixtures = new Map(metadata.map(row => [row.protocol, prepare(row, opts.schemas)]))
  report.preparationUs = now() - started
  for (let cycle = -warmups; cycle < measured; cycle++) {
    if (cycle === -warmups) report.warmupStarted = new Date().toISOString()
    if (cycle === 0) report.measurementStarted = new Date().toISOString()
    report.controls.push(await control(binary, cycle))
    for (const id of rotate(ids, cycle)) {
      const row = { ...metadata.find(r => r.protocol === id), cycle, phase: phase(cycle), tests: [] }
      for (const mode of rotate(modes, cycle)) {
        assert.ok(now() - started < 150e6, 'Study exceeded its time budget')
        try {
          row.tests.push(await measure(binary, fixtures.get(id), mode))
        } catch (e) { throw new Error([cycle, id, mode, e.message].join(' '), { cause: e }) }
      }
      report.protocols.push(row)
    }
    if (cycle === -1 || (cycle + 1) % 10 === 0) console.error(phase(cycle), cycle + 1)
  }
  report.finished = new Date().toISOString()
  report.totalUs = now() - started
  report.endEnvironment = environment()
  assert.equal(digest(binary), report.binary.sha256)
  assert.equal(digest(timer), report.timer.sha256)
  report.summary = summarize(report)
  writeFileSync(opts.report, JSON.stringify(report) + '\n', { mode: 0o600, flag: 'wx' })
  console.error(report.summary.measuredSessions, 'measured,', report.summary.warmupSessions, 'warmup')
}

if (require.main === module) {
  main().catch(e => {
    console.error(e)
    process.exitCode = 1
  })
}
module.exports = { processStats, measure, control, timer, dependencies, digest, environment }
