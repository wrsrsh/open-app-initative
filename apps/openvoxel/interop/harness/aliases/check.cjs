'use strict'

const assert = require('node:assert/strict')

const errors = {
  'unknown-label': 'InvalidInput',
  'unsupported-id': 'InvalidInput',
  'missing-id': 'InvalidData',
  'string-id': 'InvalidData',
  'overflow-id': 'InvalidData',
  'missing-name': 'InvalidData',
  'malformed-status': 'InvalidData',
  'wrong-pong': 'InvalidData',
  'cut-status': 'UnexpectedEof',
  'stall-status': 'TimedOut',
  'stall-login': 'TimedOut',
  auth: 'PermissionDenied',
  'encrypted-options': 'PermissionDenied'
}

function isExplicit (test) {
  return test.mode === 'explicit' || test.explicit === true
}

function expectation (test) {
  const kind = errors[test.scenario] ?? 'join'
  const status = !isExplicit(test)
  const login = kind === 'join' || kind === 'PermissionDenied' || test.scenario === 'stall-login'
  const sockets = Number(status) + Number(login)
  return { kind, status, login, sockets }
}

// Only selected counts go into the report. Neither raw client errors nor
// peer data, source ports or identities are retained there.
function check (test, client, peer) {
  const { scenario, protocol, observed: log, timeoutMs } = test
  const { kind, status, login, sockets } = expectation(test)
  assert.equal(log.sockets, sockets, 'unexpected connection count')
  assert.equal(log.exit, kind === 'join' ? 0 : 1, 'unexpected client exit')
  assert.equal(client.ok, kind === 'join', 'wrong client success flag')
  assert.equal(client.kind, kind, 'wrong result kind')
  if (status) {
    assert.equal(log.statusProtocol, -1, 'wrong status probe ID')
    assert.equal(log.statusRequest, true, 'missing status request')
    const gotPing = !['missing-id', 'string-id', 'overflow-id', 'missing-name', 'malformed-status', 'stall-status', 'cut-status'].includes(scenario)
    assert.equal(log.gotPing, gotPing, 'unexpected status exchange')
    if (gotPing) assert.equal(log.matchingPong, scenario !== 'wrong-pong', 'wrong status pong')
    else assert.equal(log.postStatusBytes, 0, 'unexpected ping after unusable status')
  }
  if (login) {
    assert.equal(log.loginProtocol, protocol, 'wrong Login ID')
    if (status) assert.equal(log.distinctSockets, true, 'expected separate probe and Login connections')
  }
  if (kind === 'PermissionDenied') {
    assert.equal(log.refusalReplyBytes, 0, 'client wrote after encryption request')
    assert.equal(log.phases.at(-1), 'login', 'unexpected phase after refusal')
  }
  if (kind === 'TimedOut') {
    // Stall Login deliberately consumes 250 ms in status. A new full timeout
    // after detection would put the elapsed time well above this allowance.
    assert.ok(log.elapsedMs >= timeoutMs * 0.8 && log.elapsedMs <= timeoutMs + 165, 'deadline outside tolerance')
  }
  if (kind !== 'join') return
  assert.equal(client.protocol, protocol, 'wrong reported wire ID')
  assert.equal(client.joined, true)
  assert.equal(client.disconnected, true)
  assert.equal(client.entity, 71)
  assert.equal(client.joins, 1)
  assert.equal(client.teleports, 1)
  assert.equal(client.keepalives, 1)
  assert.equal(client.configurations, Number(protocol >= 764))
  assert.equal(client.compression, protocol < 47 ? null : protocol % 2 ? 9 : 0)
  assert.equal(peer.echoes, 1)
  assert.equal(peer.positions, 1)
  assert.equal(client.frames_out, peer.received)
  assert.equal(client.frames_in, peer.sent)
  assert.equal(client.decoded_bytes, peer.decodedBytes)
  assert.deepEqual([...client.position, ...client.rotation], peer.finalPose)
  Object.assign(log, {
    framesIn: peer.sent, framesOut: peer.received, keepalives: peer.echoes,
    positions: peer.positions, configurations: client.configurations,
    compression: client.compression, disconnected: client.disconnected
  })
}

module.exports = { isExplicit, expectation, check }
