import assert from 'node:assert/strict'
import { test } from 'node:test'
import { blendRoom } from '../src/room/transition.mjs'

const spot = (id, values) => ({ id, x: 0, y: 3, z: 1, targetX: 0, targetY: 1, targetZ: 0,
  color: '#ffffff', intensity: 1, angle: 30, beam: 0, ...values })
const room = (spots, values) => ({ ambient: 1, backdrop: '#ffffff', spots, duration: 1, ...values })

test('a finished change shows exactly the requested room', () => {
  const next = room([spot('key')], { ambient: .2 })
  assert.equal(blendRoom(room([]), next, 1), next)
})

test('light and backdrop pass through their middle values', () => {
  const half = blendRoom(room([], { backdrop: '#000000', ambient: 0 }), room([]), .5)
  assert.equal(half.ambient, .5)
  assert.notEqual(half.backdrop, '#000000')
  assert.notEqual(half.backdrop, '#ffffff')
})

test('a new spot fades in on its mark and a removed one fades out', () => {
  const half = blendRoom(room([spot('old')]), room([spot('new', { x: 2 })]), .5)
  assert.deepEqual(half.spots.map(({ id, x, intensity }) => [id, x, intensity]), [['new', 2, .5], ['old', 0, .5]])
})

test('three departing lamps move to three new marks without a fourth lamp', () => {
  const before = ['a', 'b', 'c'].map(id => spot(id, { x: -2 }))
  const after = ['d', 'e', 'f'].map(id => spot(id, { x: 2 }))
  const { spots } = blendRoom(room(before), room(after), .5)
  assert.deepEqual(spots.map(({ x, intensity }) => [x, intensity]), [[0, 1], [0, 1], [0, 1]])
})
