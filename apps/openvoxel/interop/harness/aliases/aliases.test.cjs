'use strict'

const test = require('node:test')
const assert = require('node:assert/strict')
const { plans, releases } = require('./plans.cjs')
const { argsFor } = require('./exercise.cjs')
const { check, expectation } = require('./check.cjs')
const { summary } = require('./run.cjs')

const codecs = releases()
const matrix = codecs.flatMap(plans)
const sample = (scenario, mode) => structuredClone(matrix.find(t => t.scenario === scenario && t.mode === mode))

test('each stable label has one explicit and one no-flag invocation', () => {
  const totals = summary(codecs, matrix)
  assert.equal(totals.labels, 84)
  assert.equal(totals.protocols, 53)
  assert.equal(totals.explicit, totals.labels)
  assert.equal(totals.automatic, totals.labels)
  assert.equal(totals.negative, 125)
  assert.equal(totals.control, 1)
  assert.equal(totals.total, 294)
  assert.equal(totals.passed, 0)
  for (const row of codecs) {
    for (const release of row.releases) {
      const positive = matrix.filter(t => t.scenario === 'join' && t.release === release)
      assert.deepEqual(positive.map(t => t.mode), ['explicit', 'automatic'])
      for (const t of positive) {
        assert.equal(t.protocol, row.protocol)
        const args = argsFor({ ...t, timeoutMs: 550 }, 1234)
        assert.equal(args[1], '127.0.0.1:1234')
        assert.equal(args.includes('--name'), false)
        if (t.mode === 'explicit') {
          assert.deepEqual(args.slice(-2), ['--protocol', release])
          assert.equal(expectation(t).sockets, 1)
        } else {
          assert.equal(args.includes('--protocol'), false)
          assert.equal(args.includes(release), false)
          assert.equal(expectation(t).sockets, 2)
        }
      }
    }
  }
})

test('ID 108 uses the pinned release cross-check and ID 4 declares its family scope', () => {
  assert.deepEqual(codecs.filter(row => row.sha256).map(row => row.protocol), [4, 108, 485, 776, 777, 778])
  assert.equal(codecs.find(row => row.protocol === 108).version, '1.9.1')
  assert.match(codecs.find(row => row.protocol === 4).source, /family/)
})

test('unsupported labels must exit in argument parsing without a connection', () => {
  const plan = sample('unknown-label', 'negative')
  const client = { ok: false, kind: 'InvalidInput' }
  plan.observed = { exit: 1, sockets: 0 }
  check(plan, client, {})
  plan.observed.sockets++
  assert.throws(() => check(plan, client, {}), /connection count/)
})

test('auto detection must use two distinct sockets and emit no authentication response', () => {
  const plan = matrix.find(t => t.scenario === 'auth' && !t.explicit)
  const client = { ok: false, kind: 'PermissionDenied' }
  const observed = {
    exit: 1, sockets: 2, statusProtocol: -1, statusRequest: true,
    gotPing: true, matchingPong: true, loginProtocol: plan.protocol,
    distinctSockets: true, refusalReplyBytes: 0, phases: ['handshaking', 'login']
  }
  check({ ...plan, observed }, client, {})
  for (const change of [
    { sockets: 1 }, { matchingPong: false }, { distinctSockets: false },
    { loginProtocol: plan.protocol + 1 }, { refusalReplyBytes: 1 },
    { phases: ['handshaking', 'login', 'play'] }
  ]) {
    assert.throws(() => check({ ...plan, observed: { ...observed, ...change } }, client, {}))
  }
  assert.throws(() => check({ ...plan, observed }, { ok: false, kind: 'TimedOut' }, {}))
})

test('a second full timeout after status fails the shared deadline check', () => {
  const plan = sample('stall-login', 'negative')
  const client = { ok: false, kind: 'TimedOut' }
  plan.timeoutMs = 550
  plan.observed = {
    sockets: 2, exit: 1, statusProtocol: -1, statusRequest: true,
    gotPing: true, matchingPong: true, distinctSockets: true,
    loginProtocol: plan.protocol, elapsedMs: 550
  }
  check(plan, client, {})
  plan.observed.elapsedMs += 250
  assert.throws(() => check(plan, client, {}), /deadline/)
})

test('auth refusal spans both selection modes of every ID', () => {
  for (const { protocol } of codecs) {
    const auth = matrix.filter(t => t.protocol === protocol && t.scenario === 'auth')
    assert.deepEqual(auth.map(t => t.explicit), [true, false])
    assert.deepEqual(auth.map(t => expectation(t).sockets), [1, 2])
  }
})

test('the malformed status check observes extra client bytes even without Login', () => {
  const plan = sample('missing-id', 'negative')
  const client = { ok: false, kind: 'InvalidData' }
  plan.observed = {
    sockets: 1, exit: 1, statusProtocol: -1, statusRequest: true,
    gotPing: false, postStatusBytes: 0
  }
  check(plan, client, {})
  plan.observed.postStatusBytes = 10
  assert.throws(() => check(plan, client, {}), /unexpected ping/)
})
