'use strict'

const { spawn } = require('node:child_process')
const { once } = require('node:events')
const { createServer } = require('node:net')
const { check } = require('./safe.cjs')
const { verify } = require('./checks.cjs')
const { radius, verifyColumns } = require('./columns.cjs')

const host = '127.0.0.1'

// A short run holds at most one exchange for comparison. Cap each individual
// program's output independently, including stderr. Never log those buffers.
function launch (file, args, timeout) {
  const child = spawn(file, args, { timeout, killSignal: 'SIGKILL' })
  let out = ''
  let err = ''
  let overflow = false
  function append (text, chunk, limit) {
    if (text.length + chunk.length <= limit && !overflow) return text + chunk
    overflow = true
    child.kill('SIGKILL')
    return ''
  }
  child.stdout.setEncoding('utf8').on('data', s => { out = append(out, s, 16 * 1024 * 1024) })
  child.stderr.setEncoding('utf8').on('data', s => { err = append(err, s, 4096) })
  // The reader may reject a bad line before the writer finishes. Verify its
  // exit code and the entire valid prefix independently of pipe closure.
  child.stdin.on('error', error => { if (error.code !== 'EPIPE') child.kill('SIGKILL') })
  const result = once(child, 'close').then(([code, signal]) => {
    check(!overflow && !signal, 'program-limit')
    return { code, out, err }
  })
  return { child, result }
}

function playback (monitor, text) {
  const program = launch(monitor, ['--plain'], 5000)
  program.child.stdin.end(text)
  return program.result
}

async function exchange (paths, peer, row, plan) {
  const server = createServer()
  const served = Promise.withResolvers()
  let socket
  let deadline
  let second = false
  const children = []
  server.on('connection', incoming => {
    if (socket) {
      second = true
      incoming.destroy()
      return
    }
    socket = incoming
    const respond = async () => {
      check(socket.localAddress === host && socket.remoteAddress === host, 'loopback-only')
      const log = { port: server.address().port }
      const closed = once(incoming, 'close')
      const flow = peer.serve(new peer.Link(incoming, row, log), { name: plan.mode }, plan.rounds, 0)
      await Promise.all([flow, closed])
      return log
    }
    respond().then(served.resolve, served.reject)
  })
  try {
    server.listen(0, host)
    await once(server, 'listening')
    const address = server.address()
    check(address.address === host && peer.host === host, 'loopback-only')
    const timeout = plan.mode === 'stall-play' ? 600 : 12000
    const start = (file, args) => {
      const item = launch(file, args, timeout + 2500)
      children.push(item.child)
      return item
    }
    const monitor = start(paths.monitor, ['--plain'])
    const observer = start(paths.observer, [])
    const columns = paths.columns && start(paths.columns, ['--radius', String(radius)])
    const source = start(paths.client, [
      'join', host + ':' + address.port, '--protocol', String(row.protocol), '--name', peer.username,
      '--until', 'disconnect', '--timeout-ms', String(timeout), '--stream'
    ])
    source.child.stdin.end()
    source.child.stdout.pipe(monitor.child.stdin)
    source.child.stdout.pipe(observer.child.stdin)
    if (columns) source.child.stdout.pipe(columns.child.stdin)
    const completed = Promise.all([served.promise, source.result, monitor.result, observer.result, columns?.result])
    const limit = new Promise((resolve, reject) => {
      deadline = setTimeout(() => reject(new Error('timeout')), timeout + 3500)
    })
    const [log, client, view, projection, tracked] = await Promise.race([completed, limit])
    check(!second, 'multiple-connections')
    const result = verify(row.protocol, plan, log, client, view, projection)
    if (columns) result.columns = verifyColumns(row.protocol, plan, client.out, tracked, peer.target)
    return { result, source: client.out, rendered: view.out }
  } finally {
    clearTimeout(deadline)
    for (const child of children) {
      if (child.exitCode === null && !child.signalCode) child.kill('SIGKILL')
    }
    socket?.destroy()
    await new Promise(resolve => server.close(resolve))
  }
}

module.exports = { exchange, playback, host }
