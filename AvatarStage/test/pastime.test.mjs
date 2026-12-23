import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Box3, Vector3 } from 'three'
import { pastime } from '../src/motion/pastime.mjs'
import { isClear } from '../src/motion/paths.mjs'
import { performer } from '../src/motion/performer.mjs'

const home = { x: .3, z: .1, yaw: 0 }
const ground = (changes = {}) => ({ width: 1, sits: true, isClear: () => true, ...changes })
const times = Array.from({ length: 6000 }, (_, i) => i / 20)
const walks = options => {
  const life = pastime(home, ground(options))
  return times.map(time => life.at(time))
}
const isHome = ({ x, z, yaw }) => Math.hypot(x - home.x, z - home.z) < 1e-6 && Math.cos((yaw - home.yaw) * Math.PI / 180) > 1 - 1e-9

test('a figure without work waits a while, wanders about and comes back again and again', () => {
  const steps = walks()
  assert.ok(steps.slice(0, 200).every(isHome), 'waits for ten seconds')
  const returns = steps.filter((step, i) => i && isHome(step) && !isHome(steps[i - 1]))
  assert.ok(returns.length >= 3, returns.length + ' returns in five minutes')
  assert.ok(Math.max(...steps.map(({ x }) => Math.abs(x - home.x))) > .5)
})

test('back in the middle it greets the audience with a smile', () => {
  const steps = walks()
  const back = steps.findIndex((step, i) => i && isHome(step) && !isHome(steps[i - 1]))
  const greeting = steps.slice(back, back + 40)
  assert.ok(greeting.some(({ gesture }) => gesture) && greeting.some(({ smile }) => smile > .9))
  assert.ok(!steps[back - 1].smile)
})

test('it sits down on a seat that is there before and until it gets up', () => {
  const steps = walks(), seated = steps.filter(({ sit }) => sit)
  assert.ok(seated.filter(({ sit }) => sit === 1).length > 200, 'rests for ten seconds')
  assert.ok(seated.every(({ seat, stride }) => seat.amount === 1 && !stride))
  assert.ok(walks({ sits: false }).every(({ sit, seat }) => !sit && !seat))
})

test('nothing jumps on the way', () => {
  walks().reduce((last, step) => {
    assert.ok(Math.hypot(step.x - last.x, step.z - last.z) < .09, 'place')
    assert.ok(Math.abs(step.yaw - last.yaw) < 45 && Math.abs((step.sit ?? 0) - (last.sit ?? 0)) < .2)
    return step
  })
})

test('it stays in its part of the stage and walks around what stands there', () => {
  const box = new Box3(new Vector3(.7, 0, -.4), new Vector3(1.2, 1, .3)), room = { minX: -.4, maxX: 1.1, minZ: -.5, maxZ: .2 }
  const steps = walks({ space: room, isClear: (from, to) => isClear(from, to, [box]) })
  assert.ok(steps.some(step => !isHome(step)))
  for (const { x, z } of steps) {
    assert.ok(x >= room.minX && x <= room.maxX && z >= room.minZ && z <= room.maxZ, x + ' ' + z)
    assert.ok(box.distanceToPoint(new Vector3(x, .5, z)) > .2, x + ' ' + z)
  }
})

test('without a free way it stays at home', () => {
  assert.ok(walks({ isClear: () => false }).every(isHome))
})

test('the way is only planned when the figure sets off, because props can still arrive until then', () => {
  let isFree = true
  const life = pastime(home, ground({ isClear: () => isFree }))
  assert.ok(isHome(life.at(0)) && isHome(life.at(11)))
  isFree = false
  assert.ok(times.every(time => isHome(life.at(time))))
})

test('a way is blocked by a prop between both ends', () => {
  const box = new Box3(new Vector3(-.2, 0, -.2), new Vector3(.2, 1, .2))
  assert.equal(isClear({ x: -2, z: 0 }, { x: 2, z: 0 }, [box]), false)
  assert.equal(isClear({ x: -2, z: 1 }, { x: 2, z: 1 }, [box]), true)
})

/** The moments at which the figure is walking or sitting far from home. */
const away = [step => step.stride > .9, step => step.sit === 1]

test('new work brings the figure back at once and nothing jumps', () => {
  for (const isAway of away) {
    const actor = performer()
    actor.set(home, 0, undefined, ground())
    const start = times.find(time => isAway(actor.at(time).step))
    const before = actor.at(start)
    actor.set(home, start, { serial: 1, phrases: [{ text: 'Hallo', start: 0, end: 60 }] })
    const after = actor.at(start)
    assert.ok(Math.hypot(after.step.x - before.step.x, after.step.z - before.step.z) < 1e-6)
    assert.equal(after.step.sit ?? 0, before.step.sit ?? 0)
    assert.ok(isHome(actor.at(start + 5).step) && !actor.at(start + 5).step.sit)
    assert.ok(times.every(time => time < 5 || isHome(actor.at(start + time).step)), 'stays while it has work')
  }
})

test('a call at home needs no way back', () => {
  const actor = performer()
  actor.set(home, 5, undefined, ground())
  actor.set(home, 6, { serial: 1, phrases: [{ text: 'Hallo', start: 0, end: 9 }] })
  assert.ok([5, 6, 7].every(time => !actor.at(time).step.isRoaming))
})

test('every new state starts the waiting anew', () => {
  const actor = performer()
  actor.set(home, 0, undefined, ground())
  actor.set(home, 10, undefined, ground())
  assert.ok(times.filter(time => time < 20).every(time => isHome(actor.at(time).step)))
  assert.ok(times.some(time => !isHome(actor.at(20 + time).step)))
})
