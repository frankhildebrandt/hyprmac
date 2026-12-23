import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Vector3 } from 'three'
import { track } from '../src/display/track.mjs'
import { facing, towardsAudience } from '../src/motion/facing.mjs'
import { rest } from '../src/motion/pose.mjs'

const standing = { yaw: 0, phase: 0, stride: 0 }
const aim = (x, more) => ({ goal: new Vector3(x, 1.3, -.8), look: 1, facing: 1, turning: 0, turned: 0, ...more })
const slide = (source, more = {}) => ({ source, side: 'right', zoom: 1, texture: { image: { width: 16, height: 9 } }, ...more })

test('the whole body turns to the side of the display, further while it points', () => {
  for (const side of [-1, 1]) {
    const open = side * facing(aim(side * 2, { facing: .8 }), standing, 0).yaw
    const pointing = side * facing(aim(side * 2), standing, 0).yaw
    assert.ok(open > 38 && open < 55, String(open))
    assert.ok(pointing > 45 && pointing < 70, String(pointing))
  }
  assert.deepEqual(facing(undefined, standing, 0), standing)
})

test('it keeps the direction of a walk and turns back a little for a gesture', () => {
  const pointing = facing(aim(2), standing, 0).yaw
  assert.equal(facing(aim(2), { ...standing, yaw: 90, stride: 1 }, 0).yaw, 90)
  const waving = facing(aim(2), standing, 1).yaw
  assert.ok(waving > 0 && waving < .7 * pointing)
})

test('small steps carry the body around, then the feet stand still', () => {
  assert.ok(facing(aim(2, { turning: 1, turned: .3 }), standing, 0).stride > .1)
  assert.equal(facing(aim(2), standing, 0).stride, 0)
})

test('the head stays with the audience unless it looks at the display', () => {
  const away = towardsAudience(rest, 50, 0), there = towardsAudience(rest, 50, 1)
  assert.equal(away.head[1] + away.spine[1], -50)
  assert.deepEqual(there, rest)
})

test('the body faces the display as long as it is open and never jumps', () => {
  const show = track(), point = { x: .8, y: .2 }
  show.set(slide('a'), 0)
  assert.equal(show.at(0).facing, 0)
  assert.deepEqual([show.at(4).facing, show.at(4).turning], [.8, 0])
  show.set(slide('a', { point }), 5)
  const before = show.at(5.4)
  assert.ok(before.facing > .8 && before.facing < 1 && before.turning > 0)
  show.set(slide('b'), 5.4)
  assert.equal(show.at(5.4).facing, before.facing)
  show.set(undefined, 9)
  assert.ok(show.at(9.5).facing < .8 && show.at(9.5).facing > 0 && show.at(9.5).turning > 0)
})
