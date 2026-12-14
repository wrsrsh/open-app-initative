'use strict'

const assert = require('node:assert/strict')
const { execFile } = require('node:child_process')
const { once } = require('node:events')
const { createServer } = require('node:net')
const { setTimeout: delay } = require('node:timers/promises')
const { Link } = require('../stress/link.cjs')
const { serve, host } = require('../stress/flow.cjs')
const { check, expectation, isExplicit } = require('./check.cjs')

assert.equal(host, '127.0.0.1')

function argsFor (test, port) {
  const args = ['join', host + ':' + port, '--until', 'disconnect',
    '--json', '--timeout-ms', String(test.timeoutMs)]
  if (isExplicit(test)) args.push('--protocol', test.release)
  return args
}

function invoke (binary, args, timeoutMs) {
  return new Promise((resolve, reject) => {
    const start = performance.now()
    const options = { timeout: timeoutMs + 900, killSignal: 'SIGKILL', maxBuffer: 65536 }
    execFile(binary, args, options, (err, stdout) => {
      if (err && (err.killed || err.code !== 1)) return reject(new Error('Client failed to run or exceeded its process limit'))
      let value
      try {
        value = JSON.parse(stdout)
      } catch {
        return reject(new Error('Client did not return one JSON result'))
      }
      resolve({ value, exit: err?.code ?? 0, elapsedMs: Math.round(performance.now() - start) })
    })
  })
}

// Retain observed wire IDs independently of the CLI JSON. serve() validates
// the Login handshake, settings, compression and replies using the peer codec.
class ObservedLink extends Link {
  async read (expected) {
    const params = await super.read(expected)
    if (expected === 'set_protocol') this.log.wireId = params.protocolVersion
    return params
  }
}

async function probe (link, test, port) {
  const { scenario, release, protocol, observed: log } = test
  const hello = await link.read('set_protocol')
  log.statusProtocol = hello.protocolVersion
  assert.equal(hello.nextState, 1)
  assert.equal(hello.serverHost, host)
  assert.equal(hello.serverPort, port)
  assert.equal(hello.protocolVersion, -1)
  link.enter('status')
  await link.read('ping_start')
  link.log.afterRequest = link.socket.bytesRead
  log.statusRequest = true
  log.gotPing = false
  if (scenario === 'stall-status') return
  if (scenario === 'stall-login') await delay(250)
  const version = { name: release, protocol }
  if (scenario === 'unsupported-id') version.protocol = 779
  if (scenario === 'missing-id') delete version.protocol
  if (scenario === 'string-id') version.protocol = String(protocol)
  if (scenario === 'overflow-id') version.protocol = 2147483648
  if (scenario === 'missing-name') delete version.name
  log.advertisedId = version.protocol ?? null
  const response = scenario === 'malformed-status' ? '{"version":' : JSON.stringify({
    version, players: { online: 0, max: 1 }, description: { text: 'Local validation' }
  })
  if (scenario === 'cut-status') return link.cut('server_info', { response })
  await link.write(link.frame('server_info', { response }))
  if (['missing-id', 'string-id', 'overflow-id', 'missing-name', 'malformed-status'].includes(scenario)) return
  const ping = await link.read('ping')
  log.gotPing = true
  const time = scenario === 'wrong-pong' ? BigInt(ping.time) ^ 1n : ping.time
  await link.write(link.frame('ping', { time }))
  log.matchingPong = BigInt(time) === BigInt(ping.time)
}

async function exercise (binary, row, plan) {
  const expected = expectation(plan)
  const timeoutMs = expected.kind === 'TimedOut' ? 550 : 2400
  const log = { sockets: 0 }
  const test = { ...plan, expected: expected.kind, timeoutMs, observed: log, ok: false }
  const server = createServer()
  const sockets = []
  const tasks = []
  const peer = {}
  let port, timer, failure, closing, statusPort
  const close = () => (closing ??= new Promise(resolve => server.close(resolve)))
  const failed = err => { failure ??= err }

  async function observe (socket, index) {
    assert.equal(socket.remoteAddress, host)
    assert.equal(socket.localAddress, host)
    const closed = new Promise(resolve => socket.once('close', resolve))
    if (index === 0 && expected.status) {
      statusPort = socket.remotePort
      const status = new ObservedLink(socket, row, {})
      await probe(status, test, port)
      await closed
      log.postStatusBytes = socket.bytesRead - status.log.afterRequest
      return
    }
    if (expected.status) {
      assert.equal(log.matchingPong, true, 'Login started before the matching pong')
      log.distinctSockets = socket !== sockets[0] && socket.remotePort !== statusPort
    }
    peer.port = port
    const link = new ObservedLink(socket, row, peer)
    await serve(link, { name: plan.scenario }, 1, 0)
    await closed
    log.loginProtocol = peer.wireId
    log.phases = peer.phases
    if (peer.bytesBeforeRefusal !== undefined) {
      log.refusalReplyBytes = socket.bytesRead - peer.bytesBeforeRefusal
    }
  }

  server.on('connection', socket => {
    const index = log.sockets++
    socket.on('error', failed)
    if (index >= expected.sockets) {
      failed(new Error('Unexpected additional connection'))
      socket.destroy()
      return
    }
    sockets.push(socket)
    tasks.push(observe(socket, index).catch(err => {
      failed(err)
      socket.destroy()
    }))
  })

  try {
    server.listen(0, host)
    await once(server, 'listening')
    assert.equal(server.address().address, host)
    port = server.address().port
    const limit = new Promise((resolve, reject) => {
      timer = setTimeout(() => reject(new Error('Outer fixture deadline')), timeoutMs + 1300)
    })
    const cli = invoke(binary, argsFor(test, port), timeoutMs)
    const result = await Promise.race([cli, limit])
    Object.assign(log, { exit: result.exit, elapsedMs: result.elapsedMs, kind: result.value.kind })
    if (result.value.ok) log.reportedId = result.value.protocol
    await Promise.race([close(), limit])
    await Promise.race([Promise.all(tasks), limit])
    if (failure) throw failure
    check(test, result.value, peer)
    test.ok = true
  } catch (err) {
    // Avoid recording an arbitrary assertion's inspected input or identity.
    test.error = err.code === 'ERR_ASSERTION'
      ? (err.generatedMessage ? 'Assertion mismatch' : err.message.split('\n')[0].slice(0, 100))
      : ['Outer fixture deadline', 'Unexpected additional connection',
          'Client failed to run or exceeded its process limit', 'Client did not return one JSON result'].includes(err.message)
          ? err.message : 'Fixture or wire error'
  } finally {
    clearTimeout(timer)
    for (const socket of sockets) socket.destroy()
    await close()
  }
  return test
}

module.exports = { argsFor, exercise, invoke }
