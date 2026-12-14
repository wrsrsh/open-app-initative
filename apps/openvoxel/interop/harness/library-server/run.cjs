'use strict'

const { openSync, writeFileSync, closeSync, realpathSync, accessSync, constants } = require('node:fs')
const { createRequire } = require('node:module')
const { join, sep } = require('node:path')
const { parseArgs } = require('node:util')
const { check, reason } = require('../monitor/safe.cjs')
const { cache, inventory, sha256, pinned } = require('../monitor/integrity.cjs')
const pins = require('../monitor/pins.json')
const { modes, host, catalogue, select, summary } = require('./matrix.cjs')
const { exchange } = require('./server.cjs')

const reference = 'a3a4135dfab7c55c34ae00b89dfe1ccad585ccb6739e3e2ce9b2114d7f074671'
const usage = 'node run.cjs --client PATH --report NEW_FILE [--suite smoke|advertised|all|defaults] ' +
  '[--client-sha256 HEX] [--modules-sha256 HEX]'

function argumentsFor (args) {
  const arg = { type: 'string' }
  const { values, tokens } = parseArgs({
    args, tokens: true,
    options: {
      client: arg, report: arg, suite: arg, 'client-sha256': arg, 'modules-sha256': arg,
      help: { type: 'boolean' }
    }
  })
  if (values.help) return values
  check(tokens.length === new Set(tokens.map(t => t.name)).size, 'duplicate-flag')
  values.suite ??= 'smoke'
  check(values.client && values.report && ['smoke', 'advertised', 'all', 'defaults'].includes(values.suite), 'usage')
  return values
}

function prepare (args) {
  const binary = realpathSync(args.client)
  accessSync(binary, constants.X_OK)
  const client = sha256(binary)
  pinned(client, args['client-sha256'] ?? reference, 'client-sha256')
  const root = cache()
  const installed = inventory(root)
  for (const [name, hash] of Object.entries(pins.packages)) {
    pinned(installed.packages[name], hash, 'package-sha256')
    check(require.resolve(name).startsWith(join(root, name) + sep), 'module-shadowed')
  }
  pinned(installed.modules, args['modules-sha256'] ?? pins.modules, 'modules-sha256')
  const fromServer = createRequire(require.resolve('minecraft-protocol'))
  check(fromServer.resolve('minecraft-data') === require.resolve('minecraft-data'), 'split-data')
  const versions = Object.fromEntries(Object.keys(pins.packages).map(name => [name, require(name + '/package.json').version]))
  const library = {
    mc: require('minecraft-protocol'),
    data: require('minecraft-data'),
    readInt: require('protodef').types.varint[0]
  }
  const contents = catalogue(library.mc, library.data)
  check(contents.rows.length === 49 && contents.unavailable.join() === '4,485,776,777,778', 'catalogue')
  return {
    binary, library, rows: select(contents.rows, args.suite), unavailable: contents.unavailable,
    identity: { client, node: process.version, versions, ...installed }
  }
}

async function run (args) {
  const { binary, library, rows, unavailable, identity } = prepare(args)
  const report = {
    kind: 'library-server-v1', suite: args.suite, host, identity, unavailable,
    onlineMode: false, timer: args.suite === 'defaults' ? 'library-defaults' : 'library-short-intervals', rows: []
  }
  let fd
  try {
    fd = openSync(args.report, 'wx', 0o600)
  } catch (error) {
    check(false, error.code === 'EEXIST' ? 'report-exists' : 'cannot-create-report')
  }
  try {
    for (const row of rows) {
      const group = { ...row, tests: [] }
      report.rows.push(group)
      for (const mode of modes) {
        const result = await exchange(library, row, mode, binary, args.suite === 'defaults')
        group.tests.push(result)
      }
    }
    report.summary = summary(report.rows)
    report.ok = report.summary.failed === 0 && report.summary.listeners === 3 * rows.length &&
      report.summary.connections === 4 * rows.length
    writeFileSync(fd, JSON.stringify(report, null, 2) + '\n')
    return report
  } finally {
    closeSync(fd)
  }
}

async function main () {
  const args = argumentsFor(process.argv.slice(2))
  if (args.help) return console.log(usage)
  const report = await run(args)
  console.log(JSON.stringify({ ok: report.ok, ...report.summary, unavailable: report.unavailable }))
  if (!report.ok) process.exitCode = 1
}

if (require.main === module) {
  main().catch(error => {
    console.error('Library server check failed (' + reason(error) + '). Use --help.')
    process.exitCode = 2
  })
}

module.exports = { argumentsFor, reference }
