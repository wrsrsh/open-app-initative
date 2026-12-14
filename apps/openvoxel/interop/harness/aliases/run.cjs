'use strict'

const assert = require('node:assert/strict')
const { createHash } = require('node:crypto')
const { accessSync, constants, existsSync, readFileSync, realpathSync, writeFileSync } = require('node:fs')
const { createRequire } = require('node:module')
const { basename } = require('node:path')
const { parseArgs } = require('node:util')
const { prepare } = require('../stress/link.cjs')
const { plans, releases } = require('./plans.cjs')
const { exercise, invoke } = require('./exercise.cjs')

const dependencies = { 'minecraft-protocol': '1.68.0', 'minecraft-data': '3.120.0' }
function sources () {
  return Object.fromEntries([
    './run.cjs', './check.cjs', './exercise.cjs', './plans.cjs',
    '../stress/link.cjs', '../stress/flow.cjs', '../peer.cjs', '../session.cjs',
    '../schema-wire.cjs', '../schema-sources.json'
  ].map(file => [file, createHash('sha256').update(readFileSync(require.resolve(file))).digest('hex')]))
}

const usage = 'node run.cjs --client FILE --sha256 DIGEST --schemas DIRECTORY --report NEW_FILE.json'

function summary (codecs, cases) {
  const count = mode => cases.filter(test => test.mode === mode).length
  return {
    labels: codecs.flatMap(row => row.releases).length, protocols: codecs.length,
    explicit: count('explicit'), automatic: count('automatic'),
    control: count('control'), negative: count('negative'),
    passed: cases.filter(test => test.ok).length, total: cases.length,
    sockets: cases.reduce((sum, item) => sum + (item.observed?.sockets ?? 0), 0),
    refusals: cases.filter(test => test.ok && test.expected === 'PermissionDenied').length
  }
}

async function main () {
  const path = { type: 'string' }
  const { values: opts } = parseArgs({ options: {
    client: path, schemas: path, sha256: path, report: path, help: { type: 'boolean' }
  } })
  if (opts.help) return console.log(usage)
  assert.ok(opts.client && opts.schemas && opts.report && opts.sha256, usage)
  assert.match(opts.sha256, /^[a-f0-9]{64}$/)
  assert.ok(!existsSync(opts.report), 'Choose a new report path')
  const binary = realpathSync(opts.client)
  const schemas = realpathSync(opts.schemas)
  accessSync(binary, constants.X_OK)
  const hash = () => createHash('sha256').update(readFileSync(binary)).digest('hex')
  assert.equal(hash(), opts.sha256, 'Unexpected client digest')
  for (const [name, version] of Object.entries(dependencies)) {
    assert.equal(require(name + '/package.json').version, version, 'Wrong package version for ' + name)
  }
  const peer = createRequire(require.resolve('minecraft-protocol'))
  assert.equal(peer.resolve('minecraft-data'), require.resolve('minecraft-data'))
  const codecs = releases()
  const listing = await invoke(binary, ['versions', '--json'], 2400)
  assert.equal(listing.exit, 0)
  assert.equal(listing.value.ok, true)
  assert.equal(listing.value.kind, 'versions')
  assert.deepEqual(listing.value.versions, codecs.map(({ protocol, releases }) => ({ protocol, releases })),
    'The advertised release list differs from the independent package catalogue')
  const report = {
    kind: 'voxel-link-release-labels-v1',
    binary: { name: basename(binary), sha256: opts.sha256 },
    node: process.version, dependencies, host: '127.0.0.1',
    started: new Date().toISOString(), listingMatched: true, serverDistributions: 0,
    sources: sources(), codecs, cases: []
  }
  for (const codec of codecs) {
    const wire = prepare(codec, schemas)
    for (const plan of plans(codec)) {
      const item = await exercise(binary, wire, plan)
      report.cases.push(item)
      if (!item.ok) console.error(item.mode, item.release, item.scenario, item.error, item.observed)
    }
  }
  assert.equal(hash(), opts.sha256, 'Client changed during the run')
  assert.deepEqual(sources(), report.sources, 'Harness changed during the run')
  report.finished = new Date().toISOString()
  report.summary = summary(codecs, report.cases)
  writeFileSync(opts.report, JSON.stringify(report, null, 2) + '\n', { mode: 0o600, flag: 'wx' })
  console.error(report.summary)
  if (report.summary.passed !== report.summary.total) process.exitCode = 1
}

if (require.main === module) {
  main().catch(err => {
    console.error(err.message)
    process.exitCode = 2
  })
}

module.exports = { summary }
