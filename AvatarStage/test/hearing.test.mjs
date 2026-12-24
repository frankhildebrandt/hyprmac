import assert from 'node:assert/strict'
import { test } from 'node:test'
import { hasTime } from '../src/motion/pastime.mjs'
import { performer } from '../src/motion/performer.mjs'
import { hearing } from '../src/speech/hearing.mjs'

const mark = { x: 0, z: 0, yaw: 0 }

/** Somebody speaks from the first to the last second, sixty times a second. */
const speak = (ear, from, to, visemes = { aa: 1 }) => {
  for (let time = from; time <= to; time += 1 / 60) ear.hear(visemes, time)
}

test('nothing was heard yet', () => {
  assert.equal(hearing().at(1), undefined)
})

test('the mouth takes the shape of the sound almost at once', () => {
  const ear = hearing()
  speak(ear, 1, 1.2)
  assert.ok(ear.at(1.2).mouth[0] > .55 && ear.at(1.2).visemes.aa > .9)
  speak(ear, 1.2, 1.4, { U: 1 })
  const { mouth: [open, width], visemes } = ear.at(1.4)
  assert.ok(open < .3 && width < .7 && visemes.aa < .05 && visemes.U > .9)
})

test('half a sound opens the mouth half way', () => {
  const ear = hearing()
  speak(ear, 1, 1.2, { aa: .5 })
  assert.ok(Math.abs(ear.at(1.2).mouth[0] - .31) < .01)
})

test('the lips never jump, whatever they hear', () => {
  const ear = hearing()
  let last = 0
  for (let i = 0; i < 300; i++) {
    const time = 1 + i / 60
    ear.hear([{ aa: 1 }, {}, { U: .4, O: .5 }, { I: 1 }][Math.floor(i / 4) % 4], time)
    const open = ear.at(time)?.mouth[0] ?? 0
    assert.ok(Math.abs(open - last) < .25, i + ': ' + last + ' ' + open)
    last = open
  }
})

test('the body rests a moment after the last word, the lips close at once', () => {
  const ear = hearing()
  speak(ear, 1, 2)
  assert.ok(ear.at(2).strength > .99)
  ear.hear({}, 2)
  assert.ok(ear.at(2.2).mouth[0] < .01 && ear.at(2.2).strength > .99)
  assert.equal(ear.at(5), undefined)
})

test('a short pause does not begin a new phrase and a long one does', () => {
  const ear = hearing()
  speak(ear, 1, 2)
  const { index } = ear.at(2)
  ear.hear({}, 2)
  const before = ear.at(2.9).strength
  assert.ok(before > 0 && before < 1)
  speak(ear, 2.9, 3.4)
  assert.equal(ear.at(3.4).index, index)
  ear.hear({}, 3.4)
  speak(ear, 8, 8.4)
  assert.equal(ear.at(8.4).index, index + 1)
})

test('speaking again while the body comes to rest does not make it jump', () => {
  const ear = hearing()
  speak(ear, 1, 2)
  ear.hear({}, 2)
  const before = ear.at(2.9).strength
  ear.hear({ aa: 1 }, 2.9)
  assert.ok(Math.abs(ear.at(2.9).strength - before) < 1e-9)
})

test('the figure moves its mouth and a hand to what is heard, without subtitles', () => {
  const actor = performer()
  actor.set(mark, 0)
  const quiet = actor.at(2)
  speak(actor, 2, 3)
  const loud = actor.at(3)
  assert.ok(loud.pose.mouth[0] > .5 && loud.pose.visemes.aa > .9)
  assert.ok(Math.abs(loud.pose.armR[3] - quiet.pose.armR[3]) + Math.abs(loud.pose.armL[3] - quiet.pose.armL[3]) > 8)
  assert.equal(loud.words, undefined)
})

test('the figure does not repeat its own voice from the loudspeaker', () => {
  const said = { serial: 1, phrases: [{ text: 'Mmmmmmmm', start: 0, end: 2 }] }
  const [alone, echoed] = [performer(), performer()]
  for (const actor of [alone, echoed]) {
    actor.set(mark, 0)
    actor.set(mark, 1, said)
  }
  speak(echoed, 1.1, 1.9)
  assert.deepEqual(echoed.at(2).pose, alone.at(2).pose)
})

test('the figure stays at its mark while it listens', () => {
  assert.ok(!hasTime({ camera: 'auto', microphone: true }))
})
