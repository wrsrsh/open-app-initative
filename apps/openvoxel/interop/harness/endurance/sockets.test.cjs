'use strict'

const assert = require('node:assert/strict')
const { test } = require('node:test')
const { auditSockets, binding, sha } = require('./sockets.cjs')

const ports = Array.from({ length: 11 }, (_, index) => 35001 + index)
const endpoint = n => '{sa_family=AF_INET, sin_port=htons(' + n + '), sin_addr=inet_addr("127.0.0.1")}'
const socketName = (fd, port) => '10 getsockname(' + fd + ', ' + endpoint(port) + ', [128 => 16]) = 0'

function fixture () {
  const lines = []
  for (const [i, port] of ports.entries()) {
    const fd = i + 21
    lines.push('10 socket(AF_INET, SOCK_STREAM|SOCK_CLOEXEC|SOCK_NONBLOCK, IPPROTO_IP) = ' + fd,
      '10 bind(' + fd + ', ' + endpoint(0) + ', 16) = 0', '10 listen(' + fd + ', 511) = 0',
      socketName(fd, port))
  }
  for (const [i, port] of ports.entries()) {
    const pid = 20 + i
    lines.push(pid + ' socket(AF_INET, SOCK_STREAM|SOCK_CLOEXEC, IPPROTO_IP) = 3',
      pid + ' connect(3, ' + endpoint(port) + ', 16) = -1 EINPROGRESS (Operation now in progress)')
  }
  for (const port of [...ports].reverse()) lines.push(socketName(21, port))
  return lines.join('\n') + '\n'
}

test('concurrent connections allow descriptor reuse without changing listener identity', () => {
  const raw = Buffer.from(fixture())
  assert.deepEqual(auditSockets(raw, binding(ports)), {
    host: '127.0.0.1', listeners: 11, connections: 11, traceSHA256: sha(raw)
  })
})

test('missing, duplicate, unassigned and reordered ports fail', () => {
  const raw = Buffer.from(fixture())
  const digest = binding(ports)
  for (const bad of [0, -1, NaN, 65536, ports[1], '1']) {
    assert.throws(() => binding([bad, ...ports.slice(1)]))
  }
  assert.throws(() => binding(ports.slice(1)))
  assert.throws(() => auditSockets(raw, binding([...ports].reverse())))
  assert.throws(() => auditSockets(raw, digest + '0'))
})

test('every socket in the trace is required and only the expected endpoints are accepted', () => {
  const original = fixture()
  const pin = binding(ports)
  const reject = text => assert.throws(() => auditSockets(Buffer.from(text), pin))
  const lines = original.trimEnd().split('\n')
  for (const [i, line] of lines.entries()) {
    reject(lines.filter((_, j) => j !== i).join('\n') + '\n')
    reject(original + line + '\n')
  }
  for (const [from, to] of [
    ['127.0.0.1', '127.0.0.2'], ['AF_INET', 'AF_INET6'], ['htons(0)', 'htons(1)'],
    ['listen(21', 'listen(22'], ['10 bind', '21 bind'], ['20 connect', '10 connect'],
    ['connect(3', 'connect(5'], ['20 socket', '21 socket'], ['htons(35001)', 'htons(35002)'],
    ['htons(35001)', 'htons(36001)'], ['EINPROGRESS', 'ECONNREFUSED']
  ]) reject(original.replace(from, to))
  reject(original.trimEnd())
})
