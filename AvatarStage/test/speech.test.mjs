import assert from 'node:assert/strict'
import { test } from 'node:test'
import { performer } from '../src/motion/performer.mjs'
import { closed, readout } from '../src/speech/readout.mjs'
import { speaker } from '../src/speech/speaker.mjs'

const speech = (serial, ...texts) =>
  ({ serial, phrases: texts.map((text, i) => ({ text, start: i * 2, end: i * 2 + 1.5 })) })

test('open vowels open the mouth and closing consonants close it', () => {
  const talk = readout('Mama')
  const samples = Array.from({ length: 101 }, (_, i) => talk.at(i / 100))
  const openings = samples.map(({ mouth }) => mouth[0])
  assert.ok(Math.max(...openings) > .5)
  const valleys = openings.filter((open, i) => i && open <= openings[i - 1] && open < (openings[i + 1] ?? 9) && open < .1)
  assert.ok(valleys.length >= 1)
  assert.ok(samples.some(({ visemes }) => visemes.PP > .8) && samples.some(({ visemes }) => visemes.aa > .8))
})

test('round vowels are narrow and groups of letters make one sound', () => {
  assert.ok(readout('uuu').at(.5).mouth[1] < .7)
  assert.ok(readout('sch').at(.3).visemes.CH > .9)
  assert.deepEqual(closed.visemes, {})
})

test('the words follow each other in reading order', () => {
  const talk = readout('Wir sehen uns, bald.')
  assert.deepEqual(talk.words, ['Wir', 'sehen', 'uns,', 'bald.'])
  assert.deepEqual([0, .3, .99].map(share => talk.at(share).word), [0, 1, 3])
})

test('a word that takes long is spoken for as long as it was heard', () => {
  const talk = readout('Am 24.12. da', [[0, .1], [.1, .8], [.9, 1]])
  assert.deepEqual([0, .09, .11, .79, .85, .91].map(share => talk.at(share).word), [0, 0, 1, 1, 1, 2])
  assert.ok(talk.at(.85).mouth[0] < .02, 'closed in the pause')
})

test('an unheard number takes longer than its few characters', () => {
  const talk = readout('59 da')
  assert.equal(talk.at(.6).word, 0)
})

test('the words of a phrase follow their own times', () => {
  const talk = speaker()
  talk.set(undefined, 0)
  talk.set({ serial: 1, phrases: [{ text: 'Ja gut', start: 1, end: 5, words: [{ start: 1, end: 1.4 }, { start: 4, end: 5 }] }] }, 10)
  assert.deepEqual([11.2, 13.9, 14.1].map(time => talk.at(time).word), [0, 0, 1])
})

test('a speech runs through its phrases once and pauses in between', () => {
  const talk = speaker()
  talk.set(undefined, 0)
  talk.set(speech(1, 'Hallo', 'Tschüss'), 10)
  assert.equal(talk.at(10.7).text, 'Hallo')
  assert.ok(talk.at(10.7).strength > .5)
  assert.equal(talk.at(11.8).mouth[0], 0)
  assert.equal(talk.at(12.7).text, 'Tschüss')
  assert.equal(talk.at(20), undefined)
  talk.set(speech(1, 'Hallo', 'Tschüss'), 21)
  assert.equal(talk.at(21.5), undefined)
})

test('a speech knows whether its words appear, also while it fades', () => {
  const talk = speaker()
  talk.set(undefined, 0)
  talk.set({ ...speech(1, 'Lalala'), subtitles: false }, 1)
  assert.ok(talk.at(1.5).mouth[0] > 0 && !talk.at(1.5).isCaptioned)
  talk.set(undefined, 1.6)
  assert.equal(talk.at(1.7).isCaptioned, false)
  talk.set(speech(2, 'Hallo'), 3)
  assert.ok(talk.at(3.5).isCaptioned)
})

test('a speech that is stopped fades instead of jumping', () => {
  const talk = speaker()
  talk.set(undefined, 0)
  talk.set(speech(1, 'Aaaaaa'), 1)
  const before = talk.at(1.8).strength
  talk.set(undefined, 1.8)
  assert.equal(talk.at(1.8).strength, before)
  assert.ok(talk.at(1.95).strength < before)
  assert.equal(talk.at(3), undefined)
})

test('a new speech takes over from the last one', () => {
  const talk = speaker()
  talk.set(undefined, 0)
  talk.set(speech(1, 'Hallo'), 1)
  talk.set(speech(2, 'Moment'), 1.5)
  assert.equal(talk.at(2).text, 'Moment')
})

test('the figure moves its mouth, its head and one hand while it talks', () => {
  const actor = performer(), mark = { x: 0, z: 0, yaw: 0 }
  actor.set(mark, 0)
  const quiet = actor.at(2)
  assert.deepEqual(quiet.pose.visemes, {})
  actor.set(mark, 2, speech(1, 'Aaaaaaaaaaaa'))
  const loud = actor.at(2.8)
  assert.ok(loud.pose.mouth[0] > .3 && loud.pose.visemes.aa > .5)
  assert.ok(Math.abs(loud.pose.armR[3] - quiet.pose.armR[3]) > 8)
  assert.equal(actor.at(9).pose.mouth[0], 0)
})

test('a speech without words says nothing', () => {
  const talk = speaker()
  talk.set({ serial: 1, phrases: [] }, 0)
  assert.equal(talk.at(.1), undefined)
})
