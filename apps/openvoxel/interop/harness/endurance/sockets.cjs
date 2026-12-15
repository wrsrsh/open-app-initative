'use strict'

// The eleven listeners exist concurrently. Their clients can connect in any
// order. Bind the trace to this particular plan without publishing the ports.
const assert = require('node:assert/strict')
const { createHash } = require('node:crypto')

const sha = data => createHash('sha256').update(data).digest('hex')

function binding (ports) {
  assert.equal(ports.length, 11)
  assert.ok(ports.every(p => Number.isInteger(p) && p > 0 && p < 65536))
  assert.equal(new Set(ports).size, ports.length)
  return sha(JSON.stringify(ports))
}

function auditSockets (raw, digest) {
  assert.match(digest, /^[a-f0-9]{64}$/)
  const listeners = new Map()
  const clients = new Map()
  const ports = new Set()
  const connected = new Set()
  const observed = new Set()
  let runner
  const text = raw.toString('utf8')
  assert.ok(text.endsWith('\n'))
  for (const line of text.slice(0, -1).split('\n')) {
    const parts = line.match(/^\s*([1-9]\d*)\s+(\w+)\((.*)\)\s+= (.+)$/)
    assert.ok(parts, 'unexpected or incomplete socket call')
    const [, pid, op, args, result] = parts
    if (!runner) runner = pid
    if (op === 'socket') {
      assert.match(result, /^\d+$/)
      if (pid === runner) {
        assert.equal(args, 'AF_INET, SOCK_STREAM|SOCK_CLOEXEC|SOCK_NONBLOCK, IPPROTO_IP')
        assert.ok(!listeners.has(result))
        listeners.set(result, { next: 'bind' })
      } else {
        assert.equal(args, 'AF_INET, SOCK_STREAM|SOCK_CLOEXEC, IPPROTO_IP')
        assert.ok(!clients.has(pid))
        clients.set(pid, result)
      }
      continue
    }
    const fd = args.split(',')[0]
    const listener = listeners.get(fd)
    if (op === 'connect') {
      assert.equal(clients.get(pid), fd)
      assert.ok(result === '0' || result === '-1 EINPROGRESS (Operation now in progress)')
      const target = args.match(/^\d+, \{sa_family=AF_INET, sin_port=htons\((\d+)\), sin_addr=inet_addr\("127\.0\.0\.1"\)\}, 16$/)
      assert.ok(target && ports.has(Number(target[1])))
      const port = Number(target[1])
      assert.ok(!connected.has(port))
      connected.add(port)
      clients.set(pid, null)
      continue
    }
    assert.equal(pid, runner)
    assert.equal(result, '0')
    if (op === 'getsockname') {
      const local = args.match(/^\d+, \{sa_family=AF_INET, sin_port=htons\((\d+)\), sin_addr=inet_addr\("127\.0\.0\.1"\)\}, \[128 => 16\]$/)
      assert.ok(local)
      const port = Number(local[1])
      if (listener?.next === 'getsockname') {
        assert.ok(!ports.has(port))
        ports.add(port)
        listener.port = port
        listener.next = null
      } else {
        // localAddress on the accepted connection may reuse a closed descriptor.
        assert.ok(connected.has(port) && !observed.has(port))
        observed.add(port)
      }
    } else {
      assert.ok(listener && listener.next === op)
      if (op === 'bind') {
        assert.equal(args, fd + ', {sa_family=AF_INET, sin_port=htons(0), sin_addr=inet_addr("127.0.0.1")}, 16')
        listener.next = 'listen'
      } else {
        assert.equal(op, 'listen')
        assert.equal(args, fd + ', 511')
        listener.next = 'getsockname'
      }
    }
  }
  assert.equal(binding([...listeners.values()].map(item => item.port)), digest)
  assert.equal(clients.size, listeners.size)
  assert.deepEqual(observed, ports)
  assert.deepEqual(connected, ports)
  return { host: '127.0.0.1', listeners: ports.size, connections: connected.size, traceSHA256: sha(raw) }
}

module.exports = { auditSockets, binding, sha }
