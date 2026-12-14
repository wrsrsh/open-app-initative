'use strict'

const { execFile } = require('node:child_process')
const { once } = require('node:events')
const { setTimeout: wait } = require('node:timers/promises')
const { host, options, command, validate } = require('./matrix.cjs')
const { observe } = require('./observe.cjs')
const { check, reason } = require('../monitor/safe.cjs')

function launch (binary, args, timeout) {
  return new Promise((resolve, reject) => {
    execFile(binary, args, { timeout: timeout + 1500, killSignal: 'SIGKILL', maxBuffer: 65536 },
      (error, stdout, stderr) => {
        try {
          const exit = error ? error.code : 0
          check(!error?.killed, 'client-deadline')
          check(Number.isInteger(exit) && !stderr, 'client-process')
          const doc = JSON.parse(stdout)
          // No free-form server or client text in failure reports.
          const client = doc.ok ? doc : { ok: false, kind: /^[A-Za-z]+$/.test(doc.kind) ? doc.kind : 'unknown' }
          resolve({ exit, client })
        } catch (err) {
          reject(err)
        }
      })
  })
}

async function exchange (library, row, mode, binary, defaults = false) {
  const config = options(row, mode, defaults)
  const timeout = defaults && mode !== 'status' ? 12500 : 5000
  const result = { mode, intervalMs: config.checkTimeoutInterval ?? null, timeout, connections: [], ok: false }
  const sockets = new Set()
  const start = performance.now()
  let server
  try {
    server = library.mc.createServer(config)
    server.on('error', () => { result.failure ??= 'server-error' })
    observe(server, library, row, result, sockets)
    await once(server, 'listening')
    const address = server.socketServer.address()
    check(address?.address === host && address.port > 0, 'server-listener')
    result.port = address.port
    Object.assign(result, await launch(binary, command(row, mode, address.port, timeout), timeout))
  } catch (error) {
    result.failure ??= reason(error)
  } finally {
    // Give the library's socket-close and timer cleanup hooks a chance to run.
    // No listener or client belongs to the next attempt.
    for (let i = 0; sockets.size && i < 25; i++) await wait(10)
    result.forced = sockets.size > 0
    for (const socket of sockets) socket.destroy()
    if (result.forced) await wait(10)
    if (server?.socketServer?.listening) {
      const closed = once(server, 'close')
      server.close()
      await closed
      result.closed = !server.socketServer.listening && !sockets.size &&
        !Object.keys(server.clients).length && server.playerCount === 0
    }
    result.wallMs = Math.round(performance.now() - start)
  }
  try {
    validate(row, result)
    result.ok = !result.failure
  } catch (error) {
    result.failure ??= reason(error)
  }
  return result
}

module.exports = { exchange }
