'use strict'

// Optional Linux attestation. Read only the two private files from the same
// run. No additional networking, process inspection or elevated privileges.
const assert = require('node:assert/strict')
const { readFileSync } = require('node:fs')

function verify (report, trace) {
  const tests = report.protocols.flatMap(p => p.tests)
  assert.ok(tests.length > 0 && tests.every(t => t.ok), 'Incomplete test run')
  assert.equal(report.host, '127.0.0.1')
  const count = { socket: 0, bind: 0, connect: 0, listen: 0 }
  const ports = []
  for (const line of trace.trim().split('\n')) {
    if (/<\.\.\. \w+ resumed>/.test(line) || /--- SIG/.test(line)) continue
    const op = line.match(/^\s*(?:\d+\s+)?(bind|socket|listen|connect)\(/)?.[1]
    assert.ok(op, 'Unexpected trace line')
    count[op]++
    if (op === 'socket') {
      assert.match(line, /socket\(AF_INET, SOCK_STREAM[|,]/)
    } else if (op !== 'listen') {
      assert.match(line, /sa_family=AF_INET, sin_port=htons\(\d+\), sin_addr=inet_addr\("127\.0\.0\.1"\)/)
      const port = Number(line.match(/htons\((\d+)\)/)[1])
      if (op === 'bind') assert.equal(port, 0, 'Expected an ephemeral listener')
      else ports.push(port)
    }
  }
  assert.equal(count.bind, tests.length)
  assert.equal(count.listen, tests.length)
  assert.equal(count.socket, 2 * tests.length)
  assert.equal(count.connect, tests.length)
  assert.deepEqual(ports, tests.map(t => t.peer.port))
  return { kind: report.kind, host: report.host, ...count }
}

if (require.main === module) {
  const [report, trace] = process.argv.slice(2)
  const summary = verify(JSON.parse(readFileSync(report, 'utf8')), readFileSync(trace, 'utf8'))
  console.log(JSON.stringify(summary))
}
module.exports = { verify }
