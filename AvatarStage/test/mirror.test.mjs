import assert from 'node:assert/strict'
import { test } from 'node:test'
import { faces, lines } from '../src/motion/faces.mjs'
import { mirror } from '../src/motion/mirror.mjs'
import { hasTime } from '../src/motion/pastime.mjs'
import { performer } from '../src/motion/performer.mjs'

const mark = { x: 0, z: 0, yaw: 0 }
const straight = { yaw: 0, pitch: 0, roll: 0, closed: 0, smile: 0 }

/** Somebody sits in front of the camera from the first to the last second. change may depend on the time. */
function sit(actor, from, to, change = {}) {
  for (let time = from; time <= to; time += 1 / 30) {
    actor.follow({ ...straight, ...(typeof change === 'function' ? change(time) : change) }, time)
  }
}

function figure() {
  const actor = performer()
  actor.set(mark, 0)
  return actor
}

test('nobody was seen yet', () => {
  assert.equal(mirror().at(1), undefined)
})

test('the figure moves its head like a mirror', () => {
  const actor = figure()
  sit(actor, 1, 3, { yaw: 30, pitch: 10, roll: -20 })
  const { pose: { head, spine }, mirroring } = actor.at(3)
  const [down, side, lean] = head.map((angle, i) => angle + spine[i])
  assert.equal(mirroring, 1)
  assert.ok(Math.abs(side + 30) < .5, 'the left of the person is on the left of the screen')
  assert.ok(Math.abs(down - 10) < .5 && Math.abs(lean - 20) < .5)
})

test('the lids follow the person and the figure no longer blinks by itself', () => {
  const actor = figure()
  sit(actor, 1, 2)
  for (let time = 2; time < 12; time += 1 / 30) {
    sit(actor, time, time)
    assert.ok(actor.at(time).pose.lids[0] < .1)
  }
  sit(actor, 12, 12.1, { closed: 1 })
  assert.ok(actor.at(12.12).pose.lids[0] > .95)
})

test('a smile of the person is one of the figure', () => {
  const actor = figure()
  sit(actor, 1, 2)
  const calm = actor.at(2).pose.mouth[2]
  sit(actor, 2, 3, { smile: 1 })
  assert.ok(calm < .3 && actor.at(3).pose.mouth[2] > .95)
})

test('the head never jumps, also when the person comes and goes', () => {
  const actor = figure()
  let last = actor.at(.9).pose.head[1]
  for (let frame = 0; frame < 480; frame++) {
    const time = .9 + frame / 60, isThere = time > 1 && time < 3 || time > 4 && time < 6
    if (isThere && frame % 2) actor.follow({ ...straight, yaw: 40 }, time)
    const next = actor.at(time).pose.head[1]
    assert.ok(Math.abs(next - last) < 3, `${Math.abs(next - last)} at ${time}`)
    last = next
  }
})

test('a hidden face changes nothing for a moment, then the figure lives on by itself', () => {
  const actor = figure()
  sit(actor, 1, 3, { yaw: 30 })
  assert.equal(actor.at(3.5).mirroring, 1)
  assert.equal(actor.at(5).mirroring, 0)
})

test('a head that turns too far stays on its shoulders', () => {
  const actor = figure()
  sit(actor, 1, 3, { yaw: 90, pitch: -80, roll: 90 })
  const { head: [up, side, lean] } = actor.at(3).pose
  assert.ok(Math.abs(side) < 50 && Math.abs(up) < 30 && Math.abs(lean) < 30)
})

test('the figure stays at its mark while it mirrors somebody', () => {
  assert.ok(!hasTime({ camera: 'auto', mirror: true }))
})

test('lines arrive whole however their bytes are cut', () => {
  const bytes = new TextEncoder().encode('{"yaw":1}\n{"yaw":2.5}\n{"ya')
  for (const size of [1, 4, 100]) {
    const taken = [], read = lines(movement => taken.push(movement.yaw))
    for (let i = 0; i < bytes.length; i += size) read(bytes.slice(i, i + size))
    assert.deepEqual(taken, [1, 2.5])
  }
})

test('the camera is on only while somebody wants to be mirrored', () => {
  const signals = []
  const face = faces('avatar://stage/face', () => {}, { open: (_, { signal }) => { signals.push(signal); return new Promise(() => {}) } })
  face.set(undefined)
  assert.equal(signals.length, 0)
  face.set(true)
  face.set(true)
  assert.equal(signals.length, 1)
  face.set(false)
  assert.ok(signals[0].aborted)
  face.set(true)
  assert.equal(signals.length, 2)
})
