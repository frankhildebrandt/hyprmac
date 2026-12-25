import assert from 'node:assert/strict'
import { test } from 'node:test'
import { MathUtils, Vector3 } from 'three'
import { figure } from '../src/figure/figure.mjs'
import { rest } from '../src/motion/pose.mjs'
import { aimOf, attend, yielding } from '../src/motion/attend.mjs'
import { performer } from '../src/motion/performer.mjs'

const aim = (goal, sign, more) => ({ goal, sign, above: false, strength: 1, look: 1, ...more })
const world = node => node.getWorldPosition(new Vector3())

/** The angle between the outstretched arm and the way to the goal. */
function miss(root, side, goal) {
  const shoulders = root.getObjectsByProperty('name', 'Shoulder').map(world)
  const wrists = root.getObjectsByProperty('name', 'Wrist').map(world)
  const index = shoulders.findIndex(({ x }) => Math.sign(x) === side)
  const arm = wrists[index].sub(shoulders[index]), way = goal.clone().sub(shoulders[index])
  return MathUtils.radToDeg(arm.angleTo(way))
}

test('the arm next to the display points at the detail and the head turns there', () => {
  const { root, update } = figure()
  for (const side of [-1, 1]) for (const y of [.7, 1.1, 1.5, 2]) for (const x of [.7, 1.4, 2.4]) {
    const goal = new Vector3(side * x, y, -.3)
    const pose = attend(rest, aim(goal, side), 1.5)
    update({ pose })
    root.updateMatrixWorld(true)
    assert.ok(miss(root, side, goal) < 14, [side, x, y, miss(root, side, goal)].join(' '))
    assert.ok(side * (pose.head[1] + pose.spine[1]) > 40)
    assert.deepEqual(pose[side > 0 ? 'armR' : 'armL'], rest.armR)
  }
})

test('without a detail only the head and the body follow', () => {
  const pose = attend(rest, aim(new Vector3(1.5, 1.3, 0), 1, { strength: 0 }), 1.5)
  assert.deepEqual(pose.armL, rest.armL)
  assert.ok(pose.head[1] > 20)
  assert.deepEqual(attend(rest, undefined, 1.5), rest)
})

test('a detail on the display comes before a notice, and a notice before the open display', () => {
  const detail = { strength: 1 }, open = { strength: 0 }, notice = { look: 1 }
  assert.equal(aimOf(detail, notice), detail)
  assert.equal(aimOf(open, notice), notice)
  assert.equal(aimOf(open, undefined), open)
  assert.equal(aimOf(undefined, notice), notice)
  assert.equal(aimOf(undefined, undefined), undefined)
})

test('during a gesture the figure faces the audience and on the way it keeps its arm down', () => {
  const free = aim(new Vector3(1, 1, 0), 1)
  assert.deepEqual(yielding(free, 0, 0), free)
  const waving = yielding(free, 1, 0), walking = yielding(free, 0, 1)
  assert.ok(waving.strength === 0 && waving.look < .3)
  assert.ok(walking.strength === 0 && walking.look === 1)
  const mirroring = yielding(free, 0, 0, 1)
  assert.ok(mirroring.strength === 1 && mirroring.look === 0, 'the person decides where the figure looks')
})

test('a gesture takes the arm back until it is over', () => {
  const actor = performer(), mark = { x: 0, z: 0, yaw: 0 }
  actor.set(mark, 0)
  assert.equal(actor.at(1).busy, 0)
  actor.set({ ...mark, gesture: { name: 'wave', serial: 1 } }, 2)
  assert.deepEqual([actor.at(2).busy, actor.at(3).busy, actor.at(6).busy], [0, 1, 0])
})
