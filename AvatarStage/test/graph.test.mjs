import assert from 'node:assert/strict'
import { test } from 'node:test'
import { arrange } from '../src/cards/graph.mjs'

const linked = pairs => pairs.map(([from, to]) => ({ from, to }))
const ranks = (count, ...pairs) => arrange(count, linked(pairs)).places.map(({ rank }) => rank)

test('every box stands behind all boxes that lead to it', () => {
  assert.deepEqual(ranks(4, [0, 1], [1, 2], [0, 2], [2, 3]), [0, 1, 2, 3])
})

test('a box that only leads somewhere stands directly before its target', () => {
  assert.deepEqual(ranks(4, [0, 1], [1, 2], [3, 2]), [0, 1, 2, 1])
})

test('a way back does not move the boxes, and runs from its source to its target', () => {
  const { places, ways } = arrange(3, linked([[0, 1], [1, 2], [2, 0]]))
  assert.deepEqual(places.map(({ rank }) => rank), [0, 1, 2])
  assert.deepEqual(ways[2].map(({ rank }) => rank), [2, 1, 0])
})

test('boxes and passing links of a rank keep their distance', () => {
  const { places, ways, breadth } = arrange(6, linked([[0, 1], [0, 2], [0, 3], [1, 4], [2, 4], [3, 5], [0, 5], [0, 4]]))
  for (const a of places) for (const b of places) {
    if (a !== b && a.rank === b.rank) assert.ok(Math.abs(a.at - b.at) >= 1 - 1e-6)
    assert.ok(a.at >= .5 - 1e-6 && a.at <= breadth - .5 + 1e-6)
  }
  for (const passing of ways.flatMap(way => way.slice(1, -1))) for (const { rank, at } of places) {
    if (rank === passing.rank) assert.ok(Math.abs(at - passing.at) > .6)
  }
})

test('links do not cross if there is an order without crossings', () => {
  const { places } = arrange(6, linked([[0, 5], [1, 4], [2, 3]]))
  const order = from => [0, 1, 2].map(i => places[from + i].at)
  const [a, b, c] = order(0), [f, e, d] = order(3)
  assert.ok((a - b) * (d - e) > 0 && (b - c) * (e - f) > 0)
})

test('a chain is a straight line and a single box needs no links', () => {
  const { places, breadth } = arrange(4, linked([[0, 1], [1, 2], [2, 3]]))
  assert.deepEqual([...new Set(places.map(({ at }) => at)), breadth], [.5, 1])
  assert.deepEqual(arrange(1, []).places, [{ rank: 0, at: .5 }])
})
