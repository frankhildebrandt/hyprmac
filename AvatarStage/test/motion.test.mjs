import assert from 'node:assert/strict'
import { test } from 'node:test'
import { gestureAt, gestures } from '../src/motion/gestures.mjs'
import { performer } from '../src/motion/performer.mjs'
import { rest } from '../src/motion/pose.mjs'
import { walk } from '../src/motion/walk.mjs'

test('every gesture starts and ends in the resting pose', () => {
  for (const [name, beats] of Object.entries(gestures)) {
    assert.deepEqual(beats[0], [0, rest], name)
    assert.deepEqual(beats.at(-1)[1], rest, name)
  }
})

test('the stage knows every gesture of the app', () => {
  assert.deepEqual(Object.keys(gestures), ['wave', 'nod', 'shake', 'present', 'think', 'cheer', 'bow', 'welcome', 'clap', 'shrug', 'surprise'])
})

test('an unknown or finished gesture leaves the figure alone', () => {
  assert.equal(gestureAt('fly', 0), undefined)
  assert.equal(gestureAt('wave', 60), undefined)
})

test('a walk faces its direction on the way and ends on the mark', () => {
  const route = walk({ x: 0, z: 0, yaw: 0 }, { x: 2, z: 0, yaw: -10 })
  const middle = route.at(route.duration / 2), end = route.at(route.duration)
  assert.ok(Math.abs(middle.yaw - 90) < 1e-6)
  assert.equal(middle.stride, 1)
  assert.deepEqual([end.x, end.z, end.stride], [2, 0, 0])
  assert.ok(Math.abs(end.yaw + 10) < 1e-6)
})

test('a turn takes the short way across 180 degrees', () => {
  const route = walk({ x: 0, z: 0, yaw: 170 }, { x: 0, z: 0, yaw: -170 })
  assert.equal(route.at(route.duration).yaw, 190)
})

test('the first mark needs no walk and a new one continues from the current place', () => {
  const actor = performer()
  actor.set({ x: 1, z: 1, yaw: 30 }, 0)
  assert.deepEqual([actor.at(0).step.x, actor.at(0).step.yaw], [1, 30])
  actor.set({ x: 3, z: 1, yaw: 30 }, 5)
  const halfway = actor.at(6).step.x
  actor.set({ x: 0, z: 1, yaw: 30 }, 6)
  assert.equal(actor.at(6).step.x, halfway)
})

test('only a new serial repeats a gesture', () => {
  const actor = performer()
  actor.set({ x: 0, z: 0, yaw: 0 }, 0)
  const at = (serial, time) => {
    actor.set({ x: 0, z: 0, yaw: 0, gesture: { name: 'wave', serial } }, time)
    return actor.at(time + .7).pose.armR[1]
  }
  assert.ok(at(1, 0) > 60)
  assert.ok(at(1, 10) < 20)
  assert.ok(at(2, 20) > 60)
})

test('a gesture that interrupts another one does not jump', () => {
  const actor = performer()
  const mark = { x: 0, z: 0, yaw: 0 }
  actor.set(mark, 0)
  actor.set({ ...mark, gesture: { name: 'cheer', serial: 1 } }, 0)
  const before = actor.at(.6).pose.armR
  actor.set({ ...mark, gesture: { name: 'nod', serial: 2 } }, .6)
  assert.deepEqual(actor.at(.6).pose.armR, before)
})

test('the first gesture after a reset plays although its number starts again', () => {
  const actor = performer(), mark = { x: 0, z: 0, yaw: 0 }, wave = { name: 'wave', serial: 1 }
  actor.set(mark, 0)
  actor.set({ ...mark, gesture: wave }, 1)
  actor.set(mark, 9)
  actor.set({ ...mark, gesture: wave }, 10)
  assert.ok(actor.at(11).busy > .9)
})

test('a gesture from before the page was loaded does not play again', () => {
  const actor = performer()
  actor.set({ x: 0, z: 0, yaw: 0, gesture: { name: 'wave', serial: 4 } }, 0)
  assert.ok(actor.at(.7).pose.armR[1] < 20)
})
