'use strict'

const { createHash } = require('node:crypto')
const { readFileSync, writeFileSync, realpathSync, accessSync, constants } = require('node:fs')
const { parseArgs } = require('node:util')
const { execFile } = require('node:child_process')
const { basename } = require('node:path')
const { createRequire } = require('node:module')
const assert = require('node:assert/strict')
const { exercise, control } = require('./session.cjs')
const mc = require('minecraft-protocol')
const data = require('minecraft-data')

const dependencies = {
  'minecraft-protocol': '1.68.0',
  'minecraft-data': '3.120.0'
}

function catalogue () {
  const ids = new Map()
  for (const row of data.versions.pc) {
    if (!row.usesNetty || !/^\d+(?:\.\d+){1,2}$/.test(row.minecraftVersion)) continue
    if (!ids.has(row.version)) ids.set(row.version, [])
    ids.get(row.version).push(row.minecraftVersion)
  }
  const advertised = new Set(mc.supportedVersions.map(v => data(v).version.version))
  return Array.from(ids, ([protocol, releases]) => {
    // A protocol number alone can resolve to a nearby *different* release.
    // Only try a codec that resolves back to exactly this wire ID by name.
    const d = protocol === 108 ? data('1.9.1-pre2') : data(protocol)
    const version = d?.version.minecraftVersion
    const row = { protocol, releases: releases.reverse(), advertised: advertised.has(protocol) }
    if (!version || data(version)?.version.version !== protocol ||
        !d.protocol?.play?.toClient?.types?.packet_login) {
      return { ...row, unavailable: 'No exact Play codec in the pinned peer' }
    }
    return {
      ...row,
      version, codecIsRelease: releases.includes(version),
      configuration: d.supportFeature('hasConfigurationState'),
      position: d.protocol.play.toServer.types.packet_teleport_confirm ? 'teleport_confirm' : 'position_look',
      encoding: d.protocol.play.toClient.types.packet_keep_alive[1][0].type
    }
  }).sort((a, b) => a.protocol - b.protocol)
}

function runBinary (path, row, mode, port, timeout) {
  const args = [mode === 'status' ? 'status' : 'join', '127.0.0.1:' + port]
  if (mode !== 'status') args.push('--name', 'LabVisitor', '--until', mode)
  args.push('--protocol', String(row.protocol), '--json')
  return new Promise((resolve, reject) => {
    execFile(path, args, { timeout, maxBuffer: 128 * 1024, killSignal: 'SIGKILL' }, (error, stdout, stderr) => {
      if (error) {
        const reason = error.killed ? 'timeout' : 'exit ' + (error.code ?? error.signal)
        return reject(new Error(reason + ' ' + (stderr || stdout).trim().slice(0, 360)))
      }
      try {
        resolve(JSON.parse(stdout))
      } catch {
        reject(new Error('Client did not return exactly one JSON value'))
      }
    })
  })
}

const usage = [
  'node peer.cjs (--client PATH | --control | --list)',
  '  [--protocol 5,47,764] [--until both|keepalive|disconnect]',
  '  [--report NEW_FILE.json] [--timeout-ms 7000]'
].join('\n')

function readOptions () {
  const text = { type: 'string' }
  const flag = { type: 'boolean' }
  const { values } = parseArgs({ options: {
    client: text, control: flag, list: flag, protocol: text, report: text,
    until: text, 'timeout-ms': text, help: flag
  } })
  if (values.help) return values
  assert.equal([values.client, values.control, values.list].filter(Boolean).length, 1, usage)
  values.until ??= 'both'
  assert.ok(['both', 'keepalive', 'disconnect'].includes(values.until), usage)
  values.timeout = Number(values['timeout-ms'] ?? 7000)
  assert.ok(Number.isInteger(values.timeout) && values.timeout >= 1000 && values.timeout <= 60000, usage)
  if (values.protocol !== undefined) {
    assert.match(values.protocol, /^\d+(?:,\d+)*$/, usage)
    values.ids = [...new Set(values.protocol.split(',').map(Number))]
  }
  return values
}

async function main () {
  const args = readOptions()
  if (args.help) return console.log(usage)
  for (const [name, version] of Object.entries(dependencies)) {
    assert.equal(require(name + '/package.json').version, version, 'Expected ' + name + '@' + version)
  }
  const serverRequire = createRequire(require.resolve('minecraft-protocol'))
  assert.equal(serverRequire.resolve('minecraft-data'), require.resolve('minecraft-data'),
    'The harness and peer must load the same minecraft-data package')
  const rows = catalogue()
  const unavailable = rows.filter(r => r.unavailable)
  if (args.list) return console.log(JSON.stringify(rows, null, 2))
  if (args.ids) {
    for (const id of args.ids) assert.ok(rows.some(r => r.protocol === id && !r.unavailable), 'No exact peer codec for ' + id)
  }
  const selected = rows.filter(r => !r.unavailable && (!args.ids || args.ids.includes(r.protocol)))
  assert.ok(selected.length, 'No testable peer codecs')
  const report = {
    kind: args.control ? 'prismarine-control' : 'external-client',
    started: new Date().toISOString(), node: process.version, dependencies,
    host: '127.0.0.1', totalReleasedProtocols: rows.length, unavailable,
    modes: args.until === 'both' ? ['status', 'keepalive', 'disconnect'] : ['status', args.until],
    protocols: []
  }
  let launch = control
  const binary = args.client && realpathSync(args.client)
  const fingerprint = () => createHash('sha256').update(readFileSync(binary)).digest('hex')
  if (binary) {
    accessSync(binary, constants.X_OK)
    report.binary = { name: basename(binary), sha256: fingerprint() }
    launch = runBinary.bind(null, binary)
  }
  for (const row of selected) {
    const tests = []
    for (const mode of report.modes) tests.push(await exercise(row, mode, launch, args.timeout))
    const ok = tests.every(t => t.ok)
    report.protocols.push({ ...row, tests, ok })
    console.error([row.protocol, row.version, ...tests.map(t => t.mode + (t.ok ? ' ✓' : ' ✗ ' + t.error))].join('  '))
  }
  if (binary) assert.equal(fingerprint(), report.binary.sha256, 'Binary changed during the run')
  report.passed = report.protocols.filter(p => p.ok).length
  report.finished = new Date().toISOString()
  const json = JSON.stringify(report, null, 2) + '\n'
  if (args.report) writeFileSync(args.report, json, { flag: 'wx', mode: 0o600 })
  else process.stdout.write(json)
  console.error(report.kind, report.passed + '/' + selected.length, 'protocols passed;', unavailable.length, 'without exact peer codecs')
  if (report.passed !== selected.length) process.exitCode = 1
}

if (require.main === module) {
  main().catch(error => {
    console.error(error.message)
    process.exitCode = 2
  })
}
module.exports = { catalogue, runBinary }
