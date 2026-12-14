'use strict'

// Supplementary fixtures only. The main peer never uses these codecs.
const assert = require('node:assert/strict')
const { readFileSync } = require('node:fs')
const { join } = require('node:path')
const { PassThrough } = require('node:stream')
const { createHash } = require('node:crypto')
const { deflateSync, inflateSync } = require('node:zlib')
const { createSplitter, createFramer } = require('minecraft-protocol/src/transforms/framing')
const types = require('minecraft-protocol/src/datatypes/compiler-minecraft')
const { ProtoDefCompiler } = require('protodef').Compiler
const [readInt, writeInt, sizeInt] = require('protodef').types.varint
const nbt = require('prismarine-nbt')

function codecs (directory, row) {
  const raw = readFileSync(join(directory, row.protocol + '.json'))
  // ProtoDef compiles a schema to executable code. Never compile a changed
  // or unrecognized file. Source URLs are documentation, never fetched here.
  assert.equal(createHash('sha256').update(raw).digest('hex'), row.sha256,
    'Schema checksum mismatch for ' + row.protocol)
  const schema = JSON.parse(raw)
  const instances = new Map()
  return (phase, direction) => {
    const key = phase + '/' + direction
    if (instances.has(key)) return instances.get(key)
    const compiler = new ProtoDefCompiler()
    compiler.addTypes(types)
    if (row.protocol === 778) {
      // This native extension in the 26.4 proposal isn't in the pinned
      // library. Our one SpawnInfo fixture uses only the raw zero value.
      compiler.addTypes({
        Read: { nullableVarInt: ['native', readInt] },
        Write: { nullableVarInt: ['native', writeInt] },
        SizeOf: { nullableVarInt: ['native', sizeInt] }
      })
    }
    compiler.addProtocol(schema, [phase, direction])
    nbt.addTypesToCompiler('big', compiler)
    const codec = compiler.compileProtoDefSync()
    instances.set(key, codec)
    return codec
  }
}

function wrap (frame, threshold) {
  if (threshold === null) return frame
  if (frame.length < threshold) return Buffer.concat([Buffer.of(0), frame])
  const header = Buffer.alloc(sizeInt(frame.length))
  writeInt(frame.length, header, 0)
  return Buffer.concat([header, deflateSync(frame)])
}

function unwrap (frame, threshold) {
  if (threshold === null) return frame
  const { value, size } = readInt(frame, 0)
  const body = frame.subarray(size)
  if (value === 0) {
    assert.ok(body.length < threshold, 'Uncompressed packet above threshold')
    return body
  }
  assert.ok(value >= threshold && value <= 65536, 'Invalid declared packet length')
  const decoded = inflateSync(body, { maxOutputLength: value })
  assert.equal(decoded.length, value)
  return decoded
}

function wire (socket, codec, log) {
  // Byte-mode iterators may coalesce adjacent packets. Preserve each
  // splitter emission even when the client pipelines several requests.
  const records = socket.pipe(createSplitter()).pipe(new PassThrough({ objectMode: true }))
  const input = records[Symbol.asyncIterator]()
  const output = createFramer()
  output.pipe(socket)
  let phase = 'handshaking'
  let threshold = null
  function write (name, params = {}) {
    const encoder = codec(phase, 'toClient')
    const payload = encoder.createPacketBuffer('packet', { name, params })
    const verified = encoder.parsePacketBuffer('packet', payload)
    assert.equal(verified.data.name, name)
    assert.equal(verified.metadata.size, payload.length)
    log.events.push('>' + name)
    output.write(wrap(payload, threshold))
  }
  async function read (expected) {
    while (log.events.length < 64) {
      const { value, done } = await input.next()
      assert.ok(!done, 'Connection ended before ' + expected)
      const bytes = unwrap(value, threshold)
      const { data, metadata } = codec(phase, 'toServer').parsePacketBuffer('packet', bytes)
      assert.equal(metadata.size, bytes.length, 'Trailing bytes in ' + data.name)
      log.events.push('<' + data.name)
      if (data.name === expected) return data.params
      // These may arrive voluntarily in between solicited responses.
      if (!['settings', 'player_loaded', 'custom_payload'].includes(data.name)) {
        assert.fail('Expected ' + expected + ', got ' + data.name)
      }
    }
    assert.fail('Too many packets before ' + expected)
  }
  return {
    write, read,
    enter (next) { phase = next; log.states.push(next) },
    compress (value) {
      threshold = value
      log.threshold = threshold
      log.compressionAfter = log.events.at(-1)
    },
    end () { output.end() }
  }
}

module.exports = { codecs, wire, wrap, unwrap }
