'use strict'

// Check the Linux syscall trace independently of the package callbacks. One
// automatic negotiation uses two successive client sockets to one listener.
const { readFileSync } = require('node:fs')
const { createHash } = require('node:crypto')
const { parseArgs } = require('node:util')
const { modes, options, validate, summary } = require('./matrix.cjs')
const { pinned } = require('../monitor/integrity.cjs')
const pins = require('../monitor/pins.json')
const { check, reason } = require('../monitor/safe.cjs')

// The pinned package catalogue, reduced to [version, canonical, protocol,
// source] in select() order. Replaying a saved report needs no npm imports.
const plans = {
  all: '04b64b3b9015e0c5e545d9e9c20232346a66f9bac66aa1757fb7461176f5b52f',
  advertised: 'ce448f34331fbffb82b19a7f1e3b5feb88646ecde4a968ce5dd8e0848b0f82e6',
  smoke: '5c9c8e57331bcfad2d8c0cc8526c35e2b6c60509cb7edf6ffb028143d0ac71b4',
  defaults: '6fb9acf9ae56de536cc1eb8848071bb01c16804df235994406ca293b10cddf99'
}

function digest (data) {
  return createHash('sha256').update(data).digest('hex')
}

function verifyReceipts (report, client) {
  const { suite, rows, identity } = report
  pinned(identity.client, client, 'client-sha256')
  for (const [name, expected] of Object.entries(pins.packages)) {
    pinned(identity.packages[name], expected, 'package-sha256')
  }
  const codecs = rows.map(r => [r.version, r.canonical, r.protocol, r.source])
  pinned(digest(JSON.stringify(codecs)), plans[suite], 'codec-plan')
  const defaults = suite === 'defaults'
  check(report.timer === (defaults ? 'library-defaults' : 'library-short-intervals'), 'timer')
  for (const row of rows) {
    check(row.tests.length === modes.length, 'incomplete-row')
    for (const [index, result] of row.tests.entries()) {
      check(result.mode === modes[index] && result.ok === true && !result.failure, 'attempt')
      const interval = options(row, result.mode, defaults).checkTimeoutInterval ?? null
      check(result.intervalMs === interval, 'interval')
      validate(row, result)
    }
  }
  const counts = summary(rows)
  check(Object.keys(report.summary).length === Object.keys(counts).length &&
    Object.entries(counts).every(([key, n]) => report.summary[key] === n), 'summary')
  return counts
}

function verify (report, trace) {
  check(report.kind === 'library-server-v1' && report.host === '127.0.0.1' &&
    report.onlineMode === false && report.ok === true && report.rows.length, 'incomplete-report')
  const expected = []
  for (const row of report.rows) {
    check(row.tests.map(t => t.mode).join() === 'status,keepalive,auto-disconnect', 'incomplete-row')
    for (const result of row.tests) {
      const count = result.mode === 'auto-disconnect' ? 2 : 1
      check(result.ok && result.closed && !result.forced && result.connections.length === count, 'incomplete-test')
      check(Number.isInteger(result.port) && result.port > 0 && result.port <= 65535, 'bad-listener')
      expected.push('socket', 'bind:0', 'listen')
      for (let i = 0; i < count; i++) expected.push('socket', 'connect:' + result.port)
    }
  }

  const counts = { socket: 0, bind: 0, listen: 0, connect: 0 }
  let n = 0
  for (const line of trace.trim().split('\n')) {
    if (/<\.\.\. \w+ resumed>/.test(line) || /--- SIG/.test(line)) continue
    const operation = line.match(/^\s*(?:\d+\s+)?(bind|socket|listen|connect)\(/)?.[1]
    check(operation, 'unexpected-trace-line')
    let actual = operation
    if (operation === 'socket') {
      check(/socket\(AF_INET, SOCK_STREAM[|,]/.test(line), 'non-ipv4-tcp')
    } else if (operation !== 'listen') {
      const addr = line.match(/sa_family=AF_INET, sin_port=htons\((\d+)\), sin_addr=inet_addr\("127\.0\.0\.1"\)/)
      check(addr, 'non-loopback-address')
      actual += ':' + addr[1]
    }
    check(expected[n++] === actual, 'unexpected-call-or-port')
    counts[operation]++
  }
  check(n === expected.length, 'incomplete-trace')
  return { kind: 'library-server-sockets-v1', host: report.host, ...counts }
}

if (require.main === module) {
  try {
    const { values, positionals, tokens } = parseArgs({
      allowPositionals: true, tokens: true,
      options: { 'client-sha256': { type: 'string' } }
    })
    check(positionals.length === 2 && tokens.filter(t => t.kind === 'option').length <= 1, 'usage')
    const [data, trace] = positionals.map(path => readFileSync(path))
    const report = JSON.parse(data.toString('utf8'))
    const result = verify(report, trace.toString('utf8'))
    const client = values['client-sha256']
    if (client !== undefined) {
      const receipts = verifyReceipts(report, client)
      Object.assign(result, {
        ok: true, clientSHA256: client, reportSHA256: digest(data), traceSHA256: digest(trace), receipts
      })
    }
    console.log(JSON.stringify(result))
  } catch (error) {
    console.error('Server audit failed (' + reason(error) + ').')
    process.exitCode = 1
  }
}

module.exports = { verify, verifyReceipts }
