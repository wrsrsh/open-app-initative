'use strict'

const { openSync, closeSync, writeFileSync } = require('node:fs')
const { parseArgs } = require('node:util')
const { check, reason } = require('./safe.cjs')
const { inventory, cache, verify } = require('./integrity.cjs')
const { plans, summary } = require('./checks.cjs')
const { exchange, playback, host } = require('./exchange.cjs')
const { replay } = require('./replay.cjs')

const usage = [
  'node run.cjs --client PATH --monitor PATH --observer PATH --schemas DIR --report NEW_FILE',
  '             [--suite smoke|all] [--client-sha256 HEX] [--monitor-sha256 HEX]',
  '             [--observer-sha256 HEX] [--modules-sha256 HEX]',
  '             [--columns PATH --columns-sha256 HEX]',
  'node run.cjs --inspect-cache'
].join('\n')

function options (args) {
  const argument = { type: 'string' }
  const flag = { type: 'boolean' }
  const { values, tokens } = parseArgs({
    args, tokens: true,
    options: {
      client: argument, monitor: argument, observer: argument, schemas: argument, report: argument,
      'client-sha256': argument, 'monitor-sha256': argument, 'observer-sha256': argument,
      columns: argument, 'columns-sha256': argument,
      'modules-sha256': argument, suite: argument, 'inspect-cache': flag, help: flag
    }
  })
  check(tokens.length === new Set(tokens.map(token => token.name)).size, 'duplicate-flag')
  if (values.help || values['inspect-cache']) {
    check(tokens.length === 1, 'unexpected-flags')
    return values
  }
  if ('columns' in values || 'columns-sha256' in values) {
    check(values.columns && values['columns-sha256'], 'column-binary-and-hash-required')
  }
  values.suite ??= 'smoke'
  check(['all', 'smoke'].includes(values.suite), 'invalid-suite')
  for (const name of ['client', 'observer', 'monitor', 'report', 'schemas']) {
    check(values[name], 'missing-option')
  }
  return values
}

async function run (args) {
  // Validate all file identities before loading any cached packet codecs.
  const { paths, identity, schemas } = verify(args)
  const peer = { ...require('../stress/link.cjs'), ...require('../stress/flow.cjs') }
  const rows = peer.rows()
  check(rows.length === 53 && new Set(rows.map(row => row.protocol)).size === 53, 'protocol-catalog')
  let fd
  try {
    fd = openSync(args.report, 'wx', 0o600)
  } catch (error) {
    check(false, error.code === 'EEXIST' ? 'report-already-exists' : 'cannot-create-report')
  }
  const report = {
    kind: 'monitor-replay-v1', host, suite: args.suite, node: process.version,
    identity, protocols: [], ok: false
  }
  let step = { stage: 'prepare' }
  try {
    for (const item of rows) {
      const tasks = plans(item.protocol, args.suite)
      if (!tasks.length) continue
      step = { stage: 'fixture', protocol: item.protocol }
      const row = peer.prepare(item, schemas)
      const group = { protocol: row.protocol, source: row.source, tests: [] }
      report.protocols.push(group)
      for (const plan of tasks) {
        step = { stage: 'exchange', protocol: row.protocol, mode: plan.mode, rounds: plan.rounds }
        const result = await exchange(paths, peer, row, plan)
        group.tests.push(result.result)
        if (!report.replay && row.protocol === 775 && plan.mode === 'soak') {
          step = { stage: 'offline-replay', protocol: 775 }
          report.replay = await replay(input => playback(paths.monitor, input), result.source, result.rendered)
        }
      }
    }
    step = { stage: 'coverage' }
    check(report.replay && summary(report.protocols).sessions === (args.suite === 'all' ? 86 : 7), 'incomplete-suite')
    report.ok = true
  } catch (error) {
    report.failure = { ...step, code: reason(error) }
  } finally {
    report.summary = summary(report.protocols)
    try {
      writeFileSync(fd, JSON.stringify(report, null, 2) + '\n')
    } finally {
      closeSync(fd)
    }
  }
  return report
}

async function main () {
  const args = options(process.argv.slice(2))
  if (args.help) return console.log(usage)
  if (args['inspect-cache']) return console.log(JSON.stringify(inventory(cache()), null, 2))
  const report = await run(args)
  console.log(JSON.stringify({ ok: report.ok, ...report.summary, failure: report.failure }))
  if (!report.ok) process.exitCode = 1
}

if (require.main === module) {
  main().catch(error => {
    console.error('monitor replay setup failed (' + reason(error) + '). Use --help.')
    process.exitCode = 2
  })
}

module.exports = { options, run }
