import assert from 'node:assert/strict'
import { test } from 'node:test'
import { entries, face, values } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { surface } from './surface.mjs'

const content = (...decisions) => ({ title: 'Was ich von dir brauche', decisions })
const merge = { text: 'Darf der Merge nach main?', proposal: 'Ja, heute', note: 'Danach kann das Release beginnen' }
const name = { text: 'Wie heißt die Karte?' }

function drawn(card, { time = 30, focus, before } = {}) {
  const now = moment(), { context, written } = surface()
  const set = (next, at) => now.set({ values: values(next), count: next.decisions.length, focus }, at)
  if (before) set(before, -30)
  set(card, 0)
  face(context, card, now.at(time), 'de')
  const find = text => written.find(entry => entry.text === text)
  return { written, words: written.map(({ text }) => text), find }
}

test('an open decision has its number, its question, the proposal and what follows from it', () => {
  const { words, find } = drawn(content(merge, name))
  for (const text of ['1', '2', merge.text, merge.proposal, merge.note, name.text]) assert.ok(words.includes(text), text)
  assert.ok(find(merge.proposal).x > find(merge.text).x && find(merge.note).y > find(merge.text).y)
  assert.ok(find(merge.note).size < find(merge.text).size)
})

test('an answer takes the place of the proposal and of the number', () => {
  const { words, find } = drawn(content({ ...merge, answer: 'Morgen' }, name))
  assert.ok(words.includes('Morgen') && !words.includes(merge.proposal) && !words.includes('1') && words.includes('2'))
  assert.equal(find('Morgen').x, drawn(content(merge, name)).find(merge.proposal).x)
})

test('the answer arrives while the proposal leaves', () => {
  const at = time => drawn(content({ ...merge, answer: 'Morgen' }), { time, before: content(merge) })
  assert.ok(at(.05).words.includes(merge.proposal) && !at(.05).words.includes('Morgen'))
  assert.ok(at(2).words.includes('Morgen') && !at(2).words.includes(merge.proposal))
})

test('five long decisions stay inside of the card and can be read', () => {
  const long = { text: 'Soll die alte Schnittstelle nach dem Update noch ein halbes Jahr lang mitlaufen, damit niemand umstellen muss?', proposal: 'Ja, aber nur lesend und mit Hinweis', note: 'Sonst müssen alle Kunden am selben Tag umstellen, auch die mit eigenen Skripten' }
  const { written } = drawn(content(...Array(5).fill(long)))
  assert.ok(written.length > 15)
  for (const { x, y, text, size, align } of written) {
    const half = text.length * size / 4, left = align === 'center' ? x - half : x
    assert.ok(left >= 129 && left + 2 * half <= 1791 && y < 1010 && size >= 24, `${text} ${x} ${y} ${size}`)
  }
})

test('the figure points at a whole decision, and the others step back', () => {
  const [first, second] = entries(surface().context, content(merge, name))
  assert.ok(first.width > .8 && second.y > first.y)
  const { find } = drawn(content(merge, name), { focus: 2 })
  assert.ok(find(merge.text).alpha < find(name.text).alpha)
})
