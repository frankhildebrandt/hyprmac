import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Vector3 } from 'three'
import { figure } from '../src/figure/figure.mjs'
import { idle } from '../src/motion/idle.mjs'
import { moods } from '../src/motion/mood.mjs'
import { performer } from '../src/motion/performer.mjs'
import { pose, rest } from '../src/motion/pose.mjs'

const seconds = Array.from({ length: 1200 }, (_, i) => i / 10)
const mark = { x: 0, z: 0, yaw: 0 }

function ankles(hips) {
  const { root, update } = figure()
  update({ pose: pose({ hips }) })
  root.updateMatrixWorld(true)
  const found = []
  root.traverse(node => { if (node.name === 'Ankle') found.push(node.getWorldPosition(new Vector3())) })
  return found
}

test('the feet stay where they are while the hips sway and sink', () => {
  const standing = ankles([0, 0, 0])
  for (const hips of [[.02, -.004, 0], [-.02, -.01, 0], [0, -.05, 0], [0, -.03, .02]]) {
    ankles(hips).forEach((ankle, i) => assert.ok(ankle.distanceTo(standing[i]) < .002, hips + ' moves by ' + ankle.distanceTo(standing[i])))
  }
})

test('a jump lifts the feet from the floor', () => {
  assert.ok(ankles([0, .08, 0]).every(({ y }, i) => y > ankles([0, 0, 0])[i].y + .07))
})

test('the standing figure shifts its weight now and then and rests in between', () => {
  const sway = seconds.map(t => idle(t).hips[0])
  assert.ok(Math.max(...sway) > .012 && Math.min(...sway) < -.012)
  const still = sway.filter((x, i) => i && Math.abs(x - sway[i - 1]) < .0004)
  assert.ok(still.length > .5 * sway.length, 'still in ' + still.length)
})

test('the hips never leave the reach of the legs and nothing jumps', () => {
  let last = idle(0)
  for (const t of seconds.slice(1)) {
    const next = idle(t)
    assert.ok(next.hips[1] <= 0)
    assert.ok(next.head.every((angle, i) => Math.abs(angle - last.head[i]) < 6), 'head at ' + t)
    last = next
  }
})

test('small moments make the figure look around, and none disturbs a speech', () => {
  const widest = calm => Math.max(...seconds.map(t => Math.abs(idle(t, calm).head[1])))
  assert.ok(widest(1) > 12)
  assert.ok(widest(0) < 6)
})

test('a mood fades in, stays below a gesture and fades out again', () => {
  const actor = performer()
  const smile = time => actor.at(time).pose.mouth[2]
  actor.set({ ...mark, mood: 'sad' }, 0)
  const sad = smile(0)
  assert.ok(sad < rest.mouth[2] - .5, 'a restored mood is there at once')
  actor.set({ ...mark, mood: 'happy' }, 10)
  assert.ok(Math.abs(smile(10) - sad) < .01)
  assert.ok(smile(12) > rest.mouth[2])
  actor.set(mark, 20)
  assert.ok(Math.abs(smile(22) - rest.mouth[2]) < .01)
})

test('a new mood in the middle of a change does not jump', () => {
  const actor = performer()
  actor.set(mark, 0)
  actor.set({ ...mark, mood: 'sad' }, 10)
  const before = actor.at(10.3).pose.mouth[2]
  actor.set({ ...mark, mood: 'happy' }, 10.3)
  assert.ok(Math.abs(actor.at(10.3).pose.mouth[2] - before) < 1e-9)
})

test('every mood only names channels of the pose', () => {
  for (const [name, change] of Object.entries(moods)) {
    for (const [channel, values] of Object.entries(change)) assert.equal(values.length, rest[channel]?.length, name + ' ' + channel)
  }
})

test('the stage may draw the figure before the first state arrives', () => {
  assert.ok(performer().at(0).pose.mouth.every(Number.isFinite))
})

test('a mood and a gesture together stay within the documented ranges', () => {
  const actor = performer()
  actor.set({ ...mark, mood: 'happy' }, 0)
  actor.set({ ...mark, mood: 'happy', gesture: { name: 'cheer', serial: 1 } }, 1)
  for (const t of [1.2, 1.5, 2, 2.5]) {
    const { mouth: [open, , smile], lids: [closed] } = actor.at(t).pose
    assert.ok(open >= 0 && Math.abs(smile) <= 1 && closed >= 0 && closed <= 1, smile + ' ' + closed)
  }
})

test('a passing feeling lies on top of the mood', () => {
  const actor = performer()
  actor.set(mark, 0)
  const smile = feeling => actor.at(5, feeling).pose.mouth[2]
  assert.ok(Math.abs(smile({ mouth: [0, 0, -.5] }) - (smile() - .5)) < 1e-9)
})
