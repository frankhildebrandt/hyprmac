import assert from 'node:assert/strict'
import { test } from 'node:test'
import { margin } from '../src/cards/style.mjs'
import { border, place, placeAt, stepOf, viewOf } from '../src/display/layout.mjs'
import { track } from '../src/display/track.mjs'

const slide = (source, more = {}) =>
  ({ source, side: 'right', zoom: 1, point: undefined, texture: { source, image: { width: 1600, height: 900 } }, ...more })

test('the display unfolds once and closes completely', () => {
  const show = track()
  assert.equal(show.at(0), undefined)
  show.set(slide('a'), 0)
  assert.equal(show.at(0).alpha, 0)
  const middle = show.at(.8).alpha
  assert.ok(middle > 0 && middle < 1)
  assert.deepEqual([show.at(3).alpha, show.at(3).outgoing], [1, undefined])
  show.set(undefined, 5)
  assert.equal(show.at(5).alpha, 1)
  assert.ok(show.at(5.6).alpha < 1)
  assert.equal(show.at(8), undefined)
})

test('the next slide blends on the same glass, a cut is immediate', () => {
  const show = track()
  show.set(slide('a'), 0)
  show.set(slide('b', { transition: 'wipe' }), 5)
  const middle = show.at(5.5)
  assert.ok(middle.outgoing.texture.source === 'a' && middle.texture.source === 'b' && middle.alpha === 1)
  assert.ok(middle.fraction > 0 && middle.fraction < 1)
  assert.equal(middle.effect, 'wipe')
  assert.equal(show.at(8).outgoing, undefined)
  show.set(slide('c', { transition: 'cut' }), 9)
  assert.ok(show.at(9).texture.source === 'c' && !show.at(9).outgoing)
})

test('a detail of the same slide glides into view and lights up', () => {
  const show = track(), point = { x: .8, y: .2, width: .2, height: .1 }
  show.set(slide('a'), 0)
  show.set(slide('a', { zoom: 2, point }), 5)
  const middle = show.at(5.4), end = show.at(8)
  assert.ok(!middle.outgoing && middle.view.size < 1 && middle.view.size > .5)
  assert.deepEqual([end.view.size, end.mark, end.glow, end.strength], [.5, point, 1, 1])
  show.set(slide('a'), 9)
  assert.ok(show.at(9.1).glow < 1 && show.at(9.1).glow > 0)
  assert.deepEqual([show.at(12).glow, show.at(12).strength], [0, 0])
})

test('nothing jumps when a new detail interrupts the last one', () => {
  const show = track()
  show.set(slide('a', { point: { x: .1, y: .1 }, zoom: 3 }), 0)
  show.set(slide('a', { point: { x: .9, y: .9 } }), 5)
  const before = show.at(5.3)
  show.set(slide('a', { point: { x: .5, y: .2 }, zoom: 2 }), 5.3)
  const after = show.at(5.3)
  for (const key of ['view', 'goal', 'glow', 'strength', 'look', 'mark']) assert.deepEqual(after[key], before[key], key)
})

test('of several quick slides the last one stays and only its picture is kept', () => {
  const show = track(), [a, b, c] = ['a', 'b', 'c'].map(name => slide(name))
  show.set(a, 0)
  show.set(b, 5)
  show.set(c, 5.2)
  assert.ok(show.uses(a.texture) && show.uses(c.texture))
  assert.equal(show.at(5.4).texture.source, 'b')
  assert.equal(show.at(9).texture.source, 'c')
  assert.ok(!show.uses(a.texture) && !show.uses(b.texture))
})

test('changing sides closes the display before it opens on the other one', () => {
  const show = track()
  show.set(slide('a'), 0)
  show.set(slide('a', { side: 'left' }), 5)
  assert.equal(show.at(5.5).side, 'right')
  assert.equal(show.at(9).side, 'left')
  assert.equal(show.at(9).alpha, 1)
})

test('the figure looks at a change and then back to the audience', () => {
  const show = track()
  show.set(slide('a'), 0)
  assert.ok(show.at(1).look > .9)
  assert.equal(show.at(10).look, 0)
  show.set(slide('a', { point: { x: .5, y: .5 } }), 11)
  assert.ok(show.at(12).look > .9)
  assert.ok(show.at(20).look > 0 && show.at(20).look < .5)
})

test('the arm shows a new slide for a moment, but not a new value or a smaller detail', () => {
  const shown = track(), first = { source: 'a', side: 'right' }
  shown.set(first, 0)
  assert.equal(shown.at(0).strength, 0)
  const raised = shown.at(1.4).strength
  assert.ok(raised > .3 && raised < .8)
  assert.equal(shown.at(4).strength, 0)
  shown.set({ ...first, size: 'large' }, 5)
  assert.equal(shown.at(6.4).strength, 0)
  shown.set({ ...first, source: 'b' }, 8)
  assert.ok(shown.at(9.4).strength > .3)
  shown.set({ ...first, source: 'b', point: { x: .5, y: .5 } }, 9.4)
  for (let time = 9.4; time < 11; time += .02) assert.ok(shown.at(time + .02).strength >= shown.at(time).strength - 1e-9)
  assert.equal(shown.at(11).strength, 1)
})

test('the display keeps clear of the figure, beside it or above it', () => {
  for (const ratio of [.6, 1, 16 / 9, 3]) for (const height of [.9, 1.5, 1.9]) {
    for (const side of ['left', 'right']) {
      const { center, width, sign } = place(1.5, ratio, side, { height })
      assert.equal(sign, side === 'left' ? -1 : 1)
      assert.ok(sign * center.x - width / 2 > .45, 'beside ' + ratio)
      const portrait = place(.6, ratio, side, { height })
      assert.ok(portrait.center.y - portrait.height / 2 > height + .2, 'above ' + ratio)
    }
  }
})

test('the display leaves room for a figure with a desk', () => {
  for (const size of ['normal', 'large']) for (const sign of [-1, 1]) {
    const { center, width } = place(1.6, 16 / 9, sign < 0 ? 'left' : 'right', { height: 1.5, reach: .8 }, size)
    assert.ok(sign * center.x - width / 2 > .8 + border)
  }
})

test('the large display is a wall that stands behind the figure and never touches it', () => {
  for (const ratio of [4 / 3, 16 / 9]) for (const height of [.9, 1.5, 1.9]) {
    const wall = place(1.6, ratio, 'right', { height }, 'large'), usual = place(1.6, ratio, 'right', { height })
    assert.ok(wall.width > usual.width * 1.6 && wall.center.z < usual.center.z)
    assert.ok(wall.center.x - wall.width / 2 > .45 && wall.center.y - wall.height / 2 > .3)
    const tall = place(.7, ratio, 'right', { height }, 'large')
    assert.ok(tall.center.y - tall.height / 2 > height + .2 && tall.width > place(.7, ratio, 'right', { height }).width)
  }
})

test('in the cinema the slide is far larger and the figure hides none of its text', () => {
  for (const height of [.9, 1.5, 1.9]) {
    const cinema = place(1.6, 16 / 9, 'right', { height }, 'cinema'), wall = place(1.6, 16 / 9, 'right', { height }, 'large')
    assert.ok(cinema.width > wall.width * 1.6 && cinema.margin < wall.margin)
    const text = cinema.center.x - cinema.width / 2 + cinema.width * margin / 1920
    assert.ok(text > .28 * height, `${height}`)
  }
  assert.deepEqual(placeAt(stepOf('large'), 1.6, 1, 'left', { height: 1.5 }), place(1.6, 1, 'left', { height: 1.5 }, 'large'))
  const half = placeAt(1.5, 1.6, 16 / 9, 'right', { height: 1.5 }).width
  assert.ok(half > place(1.6, 16 / 9, 'right', { height: 1.5 }, 'large').width && half < place(1.6, 16 / 9, 'right', { height: 1.5 }, 'cinema').width)
})

test('a display that only changes its size stays open', () => {
  const show = track()
  show.set(slide('a'), 0)
  show.set(slide('a', { size: 'large' }), 5)
  assert.deepEqual([show.at(5.5).alpha, show.at(5.5).size, show.at(5.5).outgoing], [1, 'large', undefined])
})

test('a zoomed view stays inside the picture', () => {
  assert.deepEqual(viewOf(undefined, 1), { x: 0, y: 0, size: 1 })
  assert.deepEqual(viewOf({ x: 1, y: 0 }, 2), { x: .5, y: 0, size: .5 })
})
