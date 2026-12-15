'use strict'

const { createHash } = require('node:crypto')
const { accessSync, constants, lstatSync, readdirSync, readFileSync, realpathSync } = require('node:fs')
const { createRequire } = require('node:module')
const { join, delimiter, resolve, sep } = require('node:path')
const { check } = require('./safe.cjs')
const fixtures = resolve(__dirname, '..')
const direct = ['minecraft-protocol', 'minecraft-data', 'protodef', 'prismarine-nbt']

function sha256 (file) {
  check(lstatSync(file).isFile(), 'not-regular-file')
  return createHash('sha256').update(readFileSync(file)).digest('hex')
}

function pinned (actual, expected, code) {
  check(typeof expected === 'string' && /^[a-f0-9]{64}$/.test(expected) &&
    actual === expected, code)
}

// Hash the installed files, not just package manifests. Sort relative paths,
// ignore npm bookkeeping and launchers, and reject non-regular input files.
function inventory (directory) {
  const hashes = Object.fromEntries(['all', ...direct].map(name => [name, createHash('sha256')]))
  function visit (dir, parent = '') {
    for (const name of readdirSync(dir).sort()) {
      if (name === '.bin' || name === '.package-lock.json') continue
      const path = join(dir, name)
      const rel = parent + name
      if (lstatSync(path).isDirectory()) {
        visit(path, rel + '/')
      } else {
        const row = rel + '\0' + sha256(path) + '\n'
        hashes.all.update(row)
        const top = rel.split('/')[0]
        if (direct.includes(top) && !rel.includes('/node_modules/')) hashes[top].update(row)
      }
    }
  }
  visit(directory)
  return {
    modules: hashes.all.digest('hex'),
    packages: Object.fromEntries(direct.map(name => [name, hashes[name].digest('hex')]))
  }
}

function cache () {
  const path = process.env.NODE_PATH
  check(path && !path.includes(delimiter), 'one-node-path-required')
  return realpathSync(path)
}

function binaries (args, pins) {
  const paths = {}
  const hashes = {}
  const names = ['client', 'monitor', 'observer']
  if (args.columns) names.push('columns')
  for (const name of names) {
    const path = realpathSync(args[name])
    const hash = sha256(path)
    pinned(hash, args[name + '-sha256'] ?? pins[name], name + '-sha256')
    accessSync(path, constants.X_OK)
    paths[name] = path
    hashes[name] = hash
  }
  return { paths, hashes }
}

function verify (args) {
  const pins = require('./pins.json')
  const { paths, hashes } = binaries(args, pins)
  for (const [file, hash] of Object.entries(pins.sources)) {
    pinned(sha256(join(fixtures, file)), hash, 'fixture-sha256')
  }
  const schemas = realpathSync(args.schemas)
  const sources = require('../schema-sources.json')
  for (const row of sources) {
    pinned(sha256(join(schemas, row.protocol + '.json')), row.sha256, 'schema-sha256')
  }
  const root = cache()
  const installed = inventory(root)
  for (const name of direct) {
    pinned(installed.packages[name], pins.packages[name], 'package-sha256')
  }
  pinned(installed.modules, args['modules-sha256'] ?? pins.modules, 'modules-sha256')

  // Refuse a nearer node_modules taking precedence over the checked cache.
  for (const file of ['stress/link.cjs', 'stress/flow.cjs', 'peer.cjs', 'session.cjs', 'schema-wire.cjs']) {
    const from = createRequire(join(fixtures, file))
    for (const name of direct) {
      check(from.resolve(name).startsWith(join(root, name) + sep), 'module-shadowed')
    }
  }
  const fromPeer = createRequire(require.resolve('minecraft-protocol'))
  check(fromPeer.resolve('minecraft-data') === require.resolve('minecraft-data'), 'split-protocol-data')
  return {
    paths, schemas,
    identity: {
      ...hashes, ...installed, sources: pins.sources,
      schemas: Object.fromEntries(sources.map(row => [row.protocol, row.sha256]))
    }
  }
}

module.exports = { binaries, cache, inventory, pinned, sha256, verify }
