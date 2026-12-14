'use strict'

// Check the Linux syscall trace independently of the package callbacks. One
// automatic negotiation uses two successive client sockets to one listener.
const { readFileSync } = require('node:fs')
const { check, reason } = require('../monitor/safe.cjs')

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
    const [data, trace] = process.argv.slice(2)
    console.log(JSON.stringify(verify(JSON.parse(readFileSync(data, 'utf8')), readFileSync(trace, 'utf8'))))
  } catch (error) {
    console.error('Socket audit failed (' + reason(error) + ').')
    process.exitCode = 1
  }
}

module.exports = { verify }
