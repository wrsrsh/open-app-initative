'use strict'

const assert = require('node:assert/strict')
const { PassThrough } = require('node:stream')
const { once } = require('node:events')
const { setTimeout: wait } = require('node:timers/promises')
const { createSplitter } = require('minecraft-protocol/src/transforms/framing')
const mc = require('minecraft-protocol')
const data = require('minecraft-data')
const [, writeVarInt, sizeVarInt] = require('protodef').types.varint
const { codecs, wrap, unwrap } = require('../schema-wire.cjs')
const { catalogue } = require('../peer.cjs')
const sources = require('../schema-sources.json')

function rows () {
  // Use each wire number once. The independent peer's early 108 codec
  // remains explicitly identified. Only missing IDs use extra schemas.
  return catalogue().map(row => {
    if (!row.unavailable) {
      return { protocol: row.protocol, version: row.version, source: 'prismarine', codecIsRelease: row.codecIsRelease }
    }
    const source = sources.find(s => s.protocol === row.protocol)
    assert.ok(source, 'Missing schema for ' + row.protocol)
    return { protocol: row.protocol, version: source.version, source: source.scope, sha256: source.sha256 }
  })
}

function prepare (row, schemas) {
  const extra = row.sha256 && codecs(schemas, row)
  const d = !extra && data(row.version)
  const phases = ['handshaking', 'status', 'login', 'play']
  if (row.protocol >= 764) phases.push('configuration')
  const table = {}
  for (const state of phases) {
    const options = { version: row.version, isServer: true, state, noErrorLogging: true }
    table[state] = {
      toClient: extra ? extra(state, 'toClient') : mc.createSerializer(options).proto,
      toServer: extra ? extra(state, 'toServer') : mc.createDeserializer(options).proto
    }
  }
  return { ...row, table, template: d?.loginPacket }
}

function prefix (frame) {
  const bytes = Buffer.alloc(sizeVarInt(frame.length))
  writeVarInt(frame.length, bytes, 0)
  return Buffer.concat([bytes, frame])
}

class Link {
  constructor (socket, row, log) {
    this.socket = socket
    this.row = row
    this.log = log
    this.id = row.protocol
    this.phase = 'handshaking'
    this.threshold = null
    Object.assign(log, {
      phases: [this.phase], writes: 0, splitWrites: 0, combinedWrites: 0,
      bytesSent: 0, decodedBytes: 0, sent: 0, received: 0, packets: {}
    })
    socket.setNoDelay(true)
    const split = socket.pipe(createSplitter())
    const records = split.pipe(new PassThrough({ objectMode: true }))
    socket.once('close', () => { if (!records.writableEnded) records.end() })
    this.input = records[Symbol.asyncIterator]()
  }

  enter (phase) {
    this.phase = phase
    this.log.phases.push(phase)
  }

  count (event) {
    const key = this.phase + event
    this.log.packets[key] = (this.log.packets[key] ?? 0) + 1
  }

  packet (name, params = {}) {
    return this.row.table[this.phase].toClient.createPacketBuffer('packet', { name, params })
  }

  frame (name, params = {}) {
    const packet = this.packet(name, params)
    this.count('>' + name)
    this.log.sent++
    this.log.decodedBytes += packet.length
    return prefix(wrap(packet, this.threshold))
  }

  async cut (name, params) {
    const full = prefix(wrap(this.packet(name, params), this.threshold))
    this.log.partialFrame = { name, bytesMissing: 1 }
    await this.write(full.subarray(0, -1))
    this.socket.end()
  }

  async read (expected) {
    const { done, value } = await this.input.next()
    assert.ok(!done, 'Connection closed while awaiting ' + expected)
    const payload = unwrap(value, this.threshold)
    const { data, metadata } = this.row.table[this.phase].toServer.parsePacketBuffer('packet', payload)
    this.count('<' + data.name)
    this.log.received++
    assert.equal(metadata.size, payload.length, 'Unexpected trailing bytes in ' + data.name)
    assert.equal(data.name, expected)
    return data.params
  }

  async write (bytes) {
    this.log.writes++
    this.log.bytesSent += bytes.length
    if (!this.socket.write(bytes)) await once(this.socket, 'drain')
  }

  async batch (...packets) {
    assert.ok(packets.length > 1)
    this.log.combinedWrites++
    await this.write(Buffer.concat(packets))
  }

  async fragmented (frame) {
    // Split the application writes, including a one-byte first fragment.
    // The OS remains free to combine or further divide the TCP stream.
    const cuts = [1, 2, 5, Math.floor(frame.length / 2), frame.length - 1]
    let offset = 0
    for (const cut of cuts) {
      if (cut <= offset || cut >= frame.length) continue
      await this.write(frame.subarray(offset, cut))
      this.log.splitWrites++
      offset = cut
      await wait(2)
    }
    await this.write(frame.subarray(offset))
  }
}

module.exports = { rows, prepare, Link, prefix }
