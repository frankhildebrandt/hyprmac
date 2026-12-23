import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Box3, Vector3 } from 'three'
import { checked } from '../src/addon/pastime.mjs'
import { body, surroundings } from '../src/camera.mjs'
import { figure } from '../src/figure/figure.mjs'
import { hasTime, pastime } from '../src/motion/pastime.mjs'
import { isClear } from '../src/motion/paths.mjs'
import { performer } from '../src/motion/performer.mjs'

const home = { x: .3, z: .1, yaw: 0 }
const axo = figure().pastime
/** The ways of Axo without its long waiting. */
const lively = {
  ...axo, wait: [12, 22], ways: axo.ways.map(way => way.map(stop => ({ ...stop, seconds: stop.act === 'sit' ? [13, 20] : [2, 4] }))),
}
const ground = (changes = {}) => ({ pastime: lively, width: 1, isClear: () => true, ...changes })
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

test('Axo only sets off after a long time without work and then takes its time', () => {
  const life = pastime(home, ground({ pastime: axo }))
  const steps = Array.from({ length: 6000 }, (_, i) => life.at(i / 10))
  const start = steps.findIndex(step => !isHome(step))
  assert.ok(start >= 1200, 'waits for two minutes, not ' + start / 10)
  assert.ok(steps.filter(({ sit }) => sit === 1).length >= 450, 'sits for 45 seconds')
  assert.ok(steps.reduce((fastest, { x, z }, i) => Math.max(fastest, i && 10 * Math.hypot(x - steps[i - 1].x, z - steps[i - 1].z)), 0) < .85, 'strolls')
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

test('the figure never leaves the area that the camera shows meanwhile', () => {
  const area = surroundings(home, 1, 1.5)
  for (const { x, z } of [...walks(), ...walks({ pastime: { ways: [[{ at: [9, -9] }], [{ at: [-9, 9] }]], wait: [5, 5] } })])
    assert.ok(area.containsBox(body({ x, z }, 1.5)), x + ' ' + z)
})

test('it only has time without words, a display, a talk or a notice and in the usual framing', () => {
  assert.ok(hasTime({ camera: 'auto', notices: [] }))
  for (const work of [{ speech: {} }, { display: {} }, { deck: {} }, { notices: [{}] }, { camera: 'full' }])
    assert.ok(!hasTime({ camera: 'auto', ...work }), Object.keys(work)[0])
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
    actor.set(home, 0)
    actor.roam(ground(), 0)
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
  actor.set(home, 5)
  actor.roam(ground(), 5)
  actor.set(home, 6, { serial: 1, phrases: [{ text: 'Hallo', start: 0, end: 9 }] })
  assert.ok([5, 6, 7].every(time => !actor.at(time).step.isRoaming))
})

test('every new state starts the waiting anew', () => {
  const actor = performer()
  for (const time of [0, 10]) {
    actor.set(home, time)
    actor.roam(ground(), time)
  }
  assert.ok(times.filter(time => time < 20).every(time => isHome(actor.at(time).step)))
  assert.ok(times.some(time => !isHome(actor.at(20 + time).step)))
})

/** A figure with its own things to do, one on the way and one at its mark. */
const robot = {
  wait: [5, 5],
  ways: [[{ at: [.6, -.4], act: 'scan', seconds: [4, 4] }], [{ at: [0, 0], act: 'recharge', seconds: [6, 6] }]],
}

test('a figure goes its own ways and learns which of its own acts it plays there', () => {
  const steps = walks({ pastime: robot })
  const scans = steps.filter(({ act }) => act?.name === 'scan'), rests = steps.filter(({ act }) => act?.name === 'recharge')
  assert.ok(scans.length && rests.length)
  assert.ok(scans.every(({ x, z, isRoaming }) => Math.hypot(x - home.x - .6, z - home.z + .4) < 1e-6 && isRoaming))
  assert.ok(rests.every(step => isHome(step) && !step.isRoaming), 'the camera stays close')
  assert.ok(steps.every(({ gesture, sit }) => !gesture && !sit), 'nothing it did not ask for')
})

test('an act of its own comes and goes softly', () => {
  const acts = walks({ pastime: robot }).map(({ act }) => act?.amount ?? 0)
  assert.equal(Math.max(...acts), 1)
  acts.reduce((last, amount) => {
    assert.ok(Math.abs(amount - last) < .2)
    return amount
  })
})

test('an act of its own fades when there is work', () => {
  const actor = performer()
  actor.set(home, 0)
  actor.roam(ground({ pastime: robot }), 0)
  const start = times.find(time => actor.at(time).step.act?.amount === 1), before = actor.at(start).step.act
  actor.set(home, start)
  assert.deepEqual(actor.at(start).step.act, before)
  assert.ok(actor.at(start + .25).step.act.amount < .6)
  assert.equal(actor.at(start + 1).step.act, undefined)
})

test('a figure without a pastime stays at its mark', () => {
  const actor = performer()
  actor.set(home, 0)
  actor.roam(ground({ pastime: undefined }), 0)
  assert.ok(times.every(time => isHome(actor.at(time).step)))
})

test('another figure begins with its own waiting and comes back from the way of the last one', () => {
  const actor = performer()
  actor.set(home, 0)
  actor.roam(ground(), 0)
  const start = times.find(time => actor.at(time).step.stride > .9)
  actor.roam(ground({ pastime: robot }), start)
  assert.ok(!isHome(actor.at(start).step) && isHome(actor.at(start + 4).step))
  assert.ok(times.some(time => actor.at(start + time).step.act?.name === 'scan'))
})

test('a pastime that cannot be played is refused with its reason', () => {
  const stop = change => ({ ways: [[change]] })
  assert.deepEqual([undefined, axo, robot].map(checked), [undefined, axo, robot])
  for (const [wrong, reason] of [
    [{}, /ways/], [{ ways: [] }, /ways/], [{ ways: [[]] }, /ways/], [{ ...robot, wait: [0, 0] }, /wait/],
    [stop({ act: 'dance' }), /seconds.*dance/], [stop({ seconds: 4 }), /seconds/], [stop({ at: [1] }), /at/],
    [{ ...robot, greetings: ['dance'] }, /greetings.*dance/],
  ]) assert.throws(() => checked(wrong), reason)
})
