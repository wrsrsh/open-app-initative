'use strict'

const { isDeepStrictEqual } = require('node:util')
const { check } = require('./safe.cjs')

// Independent oracle. Enumerate each column for this small radius rather than
// duplicating the extension's strip subtraction algorithm.
const radius = 2
const width = 2 * radius + 1

function enumerate (rectangles) {
  check(Array.isArray(rectangles) && rectangles.length <= 2, 'column-strip-count')
  const result = new Set()
  for (const bounds of rectangles) {
    check(Array.isArray(bounds) && bounds.length === 4 && bounds.every(Number.isSafeInteger), 'column-rectangle')
    const [x, z, endX, endZ] = bounds
    check(endX > x && endZ > z && endX - x <= width && endZ - z <= width, 'column-area')
    for (let i = x; i < endX; i++) {
      for (let j = z; j < endZ; j++) {
        const key = i + ',' + j
        check(!result.has(key), 'column-overlap')
        result.add(key)
      }
    }
  }
  return result
}

function windowAt ([x, , z]) {
  const a = Math.floor(x / 16)
  const b = Math.floor(z / 16)
  return enumerate([[a - radius, b - radius, a + radius + 1, b + radius + 1]])
}

function verifyColumns (protocol, plan, source, program, target) {
  const error = 'Column tracking failed. Check the disconnect stream and output.\n'
  check(plan.category
    ? program.code === 1 && program.err === error
    : program.code === 0 && !program.err, 'column-exit')
  const input = source.trimEnd().split('\n').map(s => JSON.parse(s))
  check(!program.out || program.out.endsWith('\n'), 'column-partial-line')
  const output = program.out ? program.out.slice(0, -1).split('\n').map(s => JSON.parse(s)) : []
  let active = new Set()
  let pose = [0, 0, 0, 0, 0]
  let positions = 0
  const counts = { changes: 0, added: 0, removed: 0 }
  for (const event of input) {
    if (!event.ok || event.event === 'keepalive') continue
    let next = new Set()
    if (event.event === 'position') {
      // Some protocols confirm just an ID. Check the projected position
      // against the peer's scripted target even on those connections.
      pose = target(protocol, positions++, pose).pose
      check(isDeepStrictEqual([...event.position, ...event.rotation], pose), 'column-peer-pose')
      next = windowAt(pose)
    } else {
      pose = [0, 0, 0, 0, 0]
    }
    if (isDeepStrictEqual(active, next)) continue
    const delta = output[counts.changes++]
    check(delta && isDeepStrictEqual(delta, {
      kind: 'column_delta', sequence: event.sequence, remove: delta.remove, add: delta.add
    }), 'column-sequence')
    const remove = enumerate(delta.remove)
    const add = enumerate(delta.add)
    check(isDeepStrictEqual(remove, new Set([...active].filter(c => !next.has(c)))), 'column-removals')
    check(isDeepStrictEqual(add, new Set([...next].filter(c => !active.has(c)))), 'column-additions')
    counts.removed += remove.size
    counts.added += add.size
    active = next
  }
  if (!plan.category) {
    check(positions === plan.rounds, 'column-position-count')
    check(!active.size && isDeepStrictEqual(output[counts.changes], {
      kind: 'column_summary', protocol, radius, events: input.length, positions: plan.rounds, ...counts
    }), 'column-summary')
  }
  check(output.length === counts.changes + Number(!plan.category), 'column-output-count')
  return counts
}

module.exports = { verifyColumns, radius }
