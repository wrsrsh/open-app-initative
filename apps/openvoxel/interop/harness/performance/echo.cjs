'use strict'

// Follow a cold-session p99 with more observations of just one exchange.
// The two adjacent pairs in a quartet run in opposite orders. Alternate
// which build opens the quartet to balance all four process positions.
const assert = require('node:assert/strict')
const { existsSync, readFileSync, realpathSync, writeFileSync } = require('node:fs')
const { parseArgs } = require('node:util')
const { prepare, rows } = require('../stress/link.cjs')
const { host } = require('../stress/flow.cjs')
const { measure, timer, digest, environment, dependencies } = require('./run.cjs')
const { now } = require('./fixture.cjs')
const { ids, validate, phase } = require('./stats.cjs')
const { describe } = require('./cold.cjs')
const { windows } = require('./windows.cjs')

const builds = ['baseline', 'candidate']
const plan = smoke => smoke ? { warmups: 1, measured: 2 } : { warmups: 50, measured: 5000 }

function order (cycle, reverse) {
  const [a, b] = (cycle + Number(reverse)) % 2 ? builds.slice().reverse() : builds
  return [a, b, b, a]
}

function checkPins (pins) {
  for (const build of builds) assert.match(pins[build], /^[0-9a-f]{64}$/)
  assert.notEqual(pins.baseline, pins.candidate)
}

function summarize (report) {
  assert.equal(report.host, '127.0.0.1')
  assert.ok(['paired-echo', 'paired-echo-smoke'].includes(report.kind))
  assert.equal(typeof report.reverse, 'boolean')
  assert.deepEqual(report.plan, plan(report.kind === 'paired-echo-smoke'))
  assert.deepEqual(report.dependencies, dependencies)
  assert.equal(report.timer.path, timer)
  assert.match(report.timer.sha256, /^[a-f0-9]{64}$/)
  assert.ok(Date.parse(report.started) < Date.parse(report.finished))
  assert.equal(report.protocols.length, 1)
  const { tests, ...row } = report.protocols[0]
  assert.ok(ids.includes(row.protocol))
  assert.deepEqual(row, rows().find(r => r.protocol === row.protocol))
  const { warmups, measured } = report.plan
  assert.equal(tests.length, (warmups + measured) * 4)
  const data = { baseline: [], candidate: [] }
  for (let cycle = -warmups; cycle < measured; cycle++) {
    const sequence = order(cycle, report.reverse)
    for (const [slot, build] of sequence.entries()) {
      const t = tests[4 * (cycle + warmups) + slot]
      assert.equal(t.build, build)
      assert.equal(t.cycle, cycle)
      assert.equal(t.slot, slot)
      assert.equal(t.ok, true)
      assert.equal(t.mode, 'keepalive')
      validate(t, row)
      const intervals = windows(t.metrics, row.protocol, t.mode)
      if (cycle >= 0) data[build].push({ session: t.metrics.sessionUs, ...intervals })
    }
  }
  const result = {}
  for (const build of builds) {
    const samples = data[build]
    assert.equal(samples.length, 2 * measured)
    result[build] = Object.fromEntries(Object.keys(samples[0]).map(key => [
      key, describe(samples.map(s => s[key]))
    ]))
  }
  return result
}

function verify (report, pins) {
  checkPins(pins)
  assert.deepEqual(report.hashes, pins)
  const summary = summarize(report)
  assert.deepEqual(report.summaryUs, summary)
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
  const row = rows().find(r => String(r.protocol) === opts.protocol && ids.includes(r.protocol))
  assert.ok(row, 'Expected one measured protocol')
  const prepared = prepare(row, opts.schemas)
  const tests = []
  const started = now()
  const report = {
    kind: opts.smoke ? 'paired-echo-smoke' : 'paired-echo', host, hashes: pins, node: process.version,
    started: new Date().toISOString(), timer: { path: timer, sha256: digest(timer) }, dependencies,
    startEnvironment: environment(), protocols: [{ ...row, tests }], plan: plan(opts.smoke), reverse: !!opts.reverse
  }
  for (let cycle = -report.plan.warmups; cycle < report.plan.measured; cycle++) {
    for (const [slot, build] of order(cycle, report.reverse).entries()) {
      assert.ok(now() - started < 360e6, 'First-echo study exceeded its budget')
      tests.push({ cycle, slot, build, ...await measure(paths[build], prepared, 'keepalive') })
    }
    if ((cycle + 1) % 500 === 0) console.error(phase(cycle), cycle + 1)
  }
  report.finished = new Date().toISOString()
  report.endEnvironment = environment()
  for (const build of builds) assert.equal(digest(paths[build]), pins[build])
  assert.equal(digest(timer), report.timer.sha256)
  report.summaryUs = summarize(report)
  writeFileSync(opts.report, JSON.stringify(report) + '\n', { flag: 'wx', mode: 0o600 })
  console.log(report.plan.measured * 2, 'measured per build')
}

async function main () {
  const text = { type: 'string' }
  const flag = { type: 'boolean' }
  const { values, tokens } = parseArgs({ tokens: true, options: {
    baseline: text, candidate: text, 'baseline-sha256': text, 'candidate-sha256': text,
    schemas: text, protocol: text, report: text, reverse: flag, smoke: flag, review: flag
  } })
  assert.ok(values.report && tokens.length === new Set(tokens.map(t => t.name)).size)
  const pins = { baseline: values['baseline-sha256'], candidate: values['candidate-sha256'] }
  checkPins(pins)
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
module.exports = { order, verify }
