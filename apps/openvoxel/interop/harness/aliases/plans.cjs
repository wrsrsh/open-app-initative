'use strict'

// Expected stable labels from the peer catalogue, independent of the Rust
// binary's own version listing. Multiple labels can share the same wire ID.
const assert = require('node:assert/strict')
const { catalogue } = require('../peer.cjs')
const sources = require('../schema-sources.json')

function releases () {
  const rows = catalogue().map(row => {
    const extra = sources.find(source => source.protocol === row.protocol)
    assert.ok(extra || !row.unavailable, 'Missing peer codec ' + row.protocol)
    const codec = extra
      ? { protocol: row.protocol, version: extra.version, source: extra.scope, sha256: extra.sha256 }
      : { protocol: row.protocol, version: row.version, source: 'prismarine' }
    return { ...codec, releases: row.releases }
  })
  const ids = rows.map(row => row.protocol)
  const names = rows.flatMap(row => row.releases)
  assert.equal(ids.length, 53, 'Review the protocol inventory before extending this matrix')
  assert.equal(names.length, 84, 'Review the stable release inventory before extending this matrix')
  assert.equal(new Set(ids).size, ids.length)
  assert.equal(new Set(names).size, names.length)
  return rows
}

// The negative matrix checks what the client actually does on the wire.
// It also checks the exact failure classification and a nonzero exit code.
function plans (row) {
  const cases = []
  const { protocol, releases } = row
  for (const release of releases) {
    cases.push({ mode: 'explicit', release, protocol, scenario: 'join' })
    cases.push({ mode: 'automatic', release, protocol, scenario: 'join' })
  }
  function negative (scenario, explicit, release = releases.at(-1)) {
    cases.push({ mode: 'negative', release, protocol: scenario === 'unknown-label' ? null : protocol, scenario, explicit })
  }
  for (const explicit of [true, false]) negative('auth', explicit)
  if (protocol === 778) {
    for (const explicit of [true, false]) negative('encrypted-options', explicit)
    for (const label of ['1.7.3', '1.8.0', '1.21.12', '26.4-pre1', '26.5', 'v26.4', '26.4 ']) {
      negative('unknown-label', true, label)
    }
    for (const scenario of [
      'unsupported-id', 'missing-id', 'string-id', 'overflow-id', 'missing-name', 'malformed-status',
      'wrong-pong', 'stall-status', 'stall-login', 'cut-status'
    ]) negative(scenario, false)
    // Advertise a contradictory display label. Negotiation must use the ID.
    cases.push({ mode: 'control', release: '1.7.2', protocol, scenario: 'display-mismatch' })
  }
  return cases
}
module.exports = { releases, plans }
