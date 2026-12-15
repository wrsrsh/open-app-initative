'use strict'

// Pair short-lived processes back-to-back with one prepared peer. The paced
// soak remains in run.cjs and contributes no observations to this study.
const assert = require('node:assert/strict')
const { existsSync, readFileSync, realpathSync, writeFileSync } = require('node:fs')
const { parseArgs } = require('node:util')
const { prepare, rows } = require('../stress/link.cjs')
const { host } = require('../stress/flow.cjs')
const { now } = require('./fixture.cjs')
const { ids, phase, rotate, distribution, validate } = require('./stats.cjs')
const { measure, control, timer, dependencies, digest, environment } = require('./run.cjs')

const builds = ['baseline', 'candidate']
const modes = ['status', 'join', 'keepalive']
const plan = smoke => smoke ? { warmups: 1, measured: 2 } : { warmups: 30, measured: 1500 }

function order (cycle, slot, reverse) {
  return rotate(builds, cycle + slot + Number(reverse))
}

function describe (values) {
  return {
    ...distribution(values),
    above2ms: values.filter(v => v > 2000).length,
    above8ms: values.filter(v => v > 8000).length
  }
}

function summarize (report) {
  assert.equal(report.host, '127.0.0.1')
  assert.ok(['paired-cold-smoke', 'paired-cold'].includes(report.kind))
  assert.equal(typeof report.reverse, 'boolean')
  assert.deepEqual(report.plan, plan(report.kind === 'paired-cold-smoke'))
  assert.deepEqual(report.dependencies, dependencies)
  assert.equal(report.timer.peak, '%M')
  assert.match(report.timer.sha256, /^[a-f0-9]{64}$/)
  const { warmups, measured } = report.plan
  const codecs = rows().filter(r => ids.includes(r.protocol))
  assert.deepEqual(codecs.map(r => r.protocol), ids)
  assert.equal(report.protocols.length, (warmups + measured) * ids.length)
  assert.equal(report.controls.length, (warmups + measured) * 2)
  const groups = new Map()
  const help = { baseline: [], candidate: [] }
  for (let i = 0; i < warmups + measured; i++) {
    const cycle = i - warmups
    const controls = report.controls.slice(i * 2, i * 2 + 2)
    assert.deepEqual(controls.map(c => c.build), order(cycle, 0, report.reverse))
    for (const c of controls) {
      assert.equal(c.ok, true)
      assert.equal(c.phase, phase(cycle))
      assert.equal(c.cycle, cycle)
      for (const key of ['wallUs', 'peakKiB']) assert.ok(Number.isSafeInteger(c.metrics[key]) && c.metrics[key] > 0)
      if (cycle >= 0) help[c.build].push(c.metrics.wallUs)
    }
    const batch = report.protocols.slice(i * ids.length, (i + 1) * ids.length)
    for (const [j, row] of batch.entries()) {
      const { tests, ...metadata } = row
      const codec = rotate(codecs, cycle)[j]
      assert.deepEqual(metadata, { ...codec, cycle })
      assert.equal(tests.length, 2 * modes.length)
      for (const [k, mode] of rotate(modes, cycle).entries()) {
        const pair = tests.slice(2 * k, 2 * k + 2)
        const slot = ids.indexOf(row.protocol) + modes.indexOf(mode)
        assert.deepEqual(pair.map(t => t.build), order(cycle, slot, report.reverse))
        for (const t of pair) {
          assert.equal(t.mode, mode)
          assert.equal(t.ok, true)
          validate(t, row)
          if (cycle < 0) continue
          const key = [row.protocol, mode, t.build].join('/')
          if (!groups.has(key)) groups.set(key, [])
          groups.get(key).push(t.metrics)
        }
      }
    }
  }
  return {
    measuredPerBuild: measured * modes.length * ids.length,
    controlsUs: Object.fromEntries(builds.map(build => [build, describe(help[build])])),
    groups: ids.flatMap(protocol => modes.map(mode => {
      const metric = mode === 'status' ? 'pingUs' : 'sessionUs'
      const group = { protocol, mode, metric }
      for (const build of builds) {
        const samples = groups.get([protocol, mode, build].join('/'))
        assert.equal(samples.length, measured)
        group[build] = {
          duration: describe(samples.map(m => m[metric])),
          peakKiB: distribution(samples.map(m => m.peakKiB))
        }
        if (mode === 'keepalive') group[build].firstPairUs = describe(samples.map(m => m.firstPairUs))
      }
      return group
    }))
  }
}

function verify (report, pins) {
  assert.deepEqual(report.hashes, pins)
  assert.ok(Date.parse(report.started) < Date.parse(report.finished))
  const summary = summarize(report)
  assert.deepEqual(report.summary, summary)
  return summary
}

async function run (opts, pins) {
  assert.equal(process.platform, 'linux')
  assert.ok(opts.schemas && !existsSync(opts.report))
  const paths = {}
  for (const build of builds) {
    paths[build] = realpathSync(opts[build])
    assert.equal(digest(paths[build]), pins[build])
  }
  for (const [key, version] of Object.entries(dependencies)) assert.equal(require(key + '/package.json').version, version)
  const started = now()
  const report = {
    kind: opts.smoke ? 'paired-cold-smoke' : 'paired-cold', host, started: new Date().toISOString(),
    reverse: !!opts.reverse, hashes: pins, plan: plan(opts.smoke), node: process.version, dependencies,
    timer: { path: timer, sha256: digest(timer), peak: '%M' }, startEnvironment: environment(),
    controls: [], protocols: []
  }
  const metadata = rows().filter(r => ids.includes(r.protocol))
  const fixtures = new Map(metadata.map(row => [row.protocol, prepare(row, opts.schemas)]))
  for (let cycle = -report.plan.warmups; cycle < report.plan.measured; cycle++) {
    for (const build of order(cycle, 0, report.reverse)) {
      report.controls.push({ build, ...await control(paths[build], cycle) })
    }
    for (const codec of rotate(metadata, cycle)) {
      const tests = []
      for (const mode of rotate(modes, cycle)) {
        const slot = ids.indexOf(codec.protocol) + modes.indexOf(mode)
        for (const build of order(cycle, slot, report.reverse)) {
          assert.ok(now() - started < 600e6, 'Cold session study exceeded its budget')
          tests.push({ build, ...await measure(paths[build], fixtures.get(codec.protocol), mode) })
        }
      }
      report.protocols.push({ ...codec, cycle, tests })
    }
    if ((cycle + 1) % 150 === 0) console.error(phase(cycle), cycle + 1)
  }
  report.finished = new Date().toISOString()
  report.endEnvironment = environment()
  for (const build of builds) assert.equal(digest(paths[build]), pins[build])
  assert.equal(digest(timer), report.timer.sha256)
  report.summary = summarize(report)
  writeFileSync(opts.report, JSON.stringify(report) + '\n', { flag: 'wx', mode: 0o600 })
  console.log(report.summary.measuredPerBuild, 'measured per build')
}

async function main () {
  const text = { type: 'string' }
  const flag = { type: 'boolean' }
  const { values, tokens } = parseArgs({ tokens: true, options: {
    baseline: text, candidate: text, 'baseline-sha256': text, 'candidate-sha256': text,
    schemas: text, report: text, reverse: flag, smoke: flag, review: flag
  } })
  assert.ok(values.report && tokens.length === new Set(tokens.map(t => t.name)).size)
  const pins = { baseline: values['baseline-sha256'], candidate: values['candidate-sha256'] }
  for (const build of builds) assert.match(pins[build], /^[a-f0-9]{64}$/)
  assert.notEqual(pins.baseline, pins.candidate)
  if (values.review) {
    assert.equal(tokens.length, 4, 'Review requires a report and both SHA-256 pins')
    const summary = verify(JSON.parse(readFileSync(values.report, 'utf8')), pins)
    process.stdout.write(JSON.stringify(summary, null, 2) + '\n')
  } else await run(values, pins)
}

if (require.main === module) {
  main().catch(error => {
    console.error(error)
    process.exitCode = 1
  })
}
module.exports = { order, describe, verify }
