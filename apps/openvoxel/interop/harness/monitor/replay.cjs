'use strict'

const { lines } = require('./checks.cjs')
const { check } = require('./safe.cjs')

// All inputs here are derived in memory from a verified 775 session.
// No socket is open during these parser-only checks.
async function replay (run, source, rendered) {
  const records = lines(source)
  const clean = lines(rendered)
  const change = (index, values) => JSON.stringify({ ...JSON.parse(records[index]), ...values })
  const failure = JSON.stringify({ ok: false, kind: 'TimedOut', error: 'PRIVATE\n\u001b[2J' })
  const sequence = 'sequence must start at one and advance by one'
  const restart = 'data after stream end, use a new pipe for a new connection'
  const malformed = 'invalid JSON or missing, repeated or mistyped fields'
  const probes = [
    ['premature-eof', 5, [], 'stream ended without a final snapshot or source error'],
    ['repeated', 4, [records[3]], sequence],
    ['skipped', 3, [records[4]], sequence],
    ['out-of-order', 4, [records[2]], sequence],
    ['clock', 3, [change(3, { session_us: 0 })], 'session clock decreased'],
    ['negative-counter', 3, [change(3, { frames_out: -1 })], malformed],
    ['counter-reset', 3, [change(3, { frames_out: 0 })], 'cumulative session counter decreased'],
    ['reconnect-before-end', 3, [records[0]], sequence],
    ['reconnect-after-end', records.length, [records[0]], restart],
    ['missing-error', 1, ['{"ok":false,"kind":"TimedOut"}'], malformed],
    ['sequenced-error', 1, [change(1, { ok: false, error: 'PRIVATE' })], 'a live stream requires only schema 1 join events'],
    ['oversize', 3, ['x'.repeat(65537)], 'record exceeds the line limit'],
    ['negative-sequence', 3, [change(3, { sequence: -1 })], malformed],
    ['protocol-change', 1, [change(1, { protocol: 778 })], 'session protocol changed']
  ]
  const results = []
  for (const [name, prefix, tail, message] of probes) {
    const out = await run([...records.slice(0, prefix), ...tail].join('\n') + '\n')
    check(out.code === 2 && out.err === 'monitor: line ' + (prefix + 1) + ': ' + message + '\n', 'replay-diagnostic')
    check(out.out === clean.slice(0, prefix).join('\n') + '\n', 'replay-prefix')
    results.push(name)
  }
  const interrupted = [records[0], records[1], failure].join('\n') + '\n'
  const expected = clean.slice(0, 2).join('\n') + '\nSOURCE ERROR category=TimedOut after=#2\n'
  const terminal = await run(interrupted)
  check(terminal.code === 1 && terminal.out === expected && !terminal.err, 'replay-redaction')
  const appended = await run(interrupted + records[0] + '\n')
  check(appended.code === 2 && appended.out === expected &&
    appended.err === 'monitor: line 4: ' + restart + '\n', 'replay-after-error')
  for (let attempt = 0; attempt < 2; attempt++) {
    const result = await run(source)
    check(result.code === 0 && result.out === rendered && !result.err, 'new-pipe-replay')
  }
  return { rejected: [...results, 'reconnect-after-failure'], redactedSourceError: true, freshPipes: 2 }
}

module.exports = { replay }
