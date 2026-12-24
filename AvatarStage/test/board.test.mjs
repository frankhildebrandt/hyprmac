import assert from 'node:assert/strict'
import { test } from 'node:test'
import { entries, face, origins, values } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { surface } from './surface.mjs'

const lanes = ['Du', 'CI', 'Review']
const content = (list, more) => ({ title: 'Wer ist am Zug?', board: { lanes, entries: list.map(([text, lane, rest]) => ({ text, lane, ...rest })), ...more } })
const start = [['#564', 'CI', { note: 'Mac-Build' }], ['#569', 'Du'], ['#566', 'Du']]

function drawn(card, { time = 30, focus, before } = {}) {
  const now = moment(), { context, written } = surface()
  const set = (next, at) => now.set({ values: values(next), count: next.board.entries.length, focus }, at)
  if (before) set(before, -30)
  set(card, 0)
  face(context, card, now.at(time), 'de')
  return { written, words: written.map(({ text }) => text), find: text => written.find(entry => entry.text === text) }
}

test('every task stands below the name of its lane, in the order of the list', () => {
  const { find } = drawn(content(start))
  assert.ok(find('#564').x > find('CI').x - 40 && find('#564').x < find('Review').x && find('#564').y > find('CI').y)
  assert.equal(find('#569').x, find('#566').x)
  assert.ok(find('#566').y > find('#569').y && find('Mac-Build').y > find('#564').y)
})

test('a lane tells how many tasks it has', () => {
  const { words } = drawn(content(start))
  assert.deepEqual(words.filter(text => /^\d$/.test(text)), ['2', '1', '0'])
})

test('a task glides to its new lane and the others close up', () => {
  const next = [start[0], ['#569', 'Review'], start[2]], at = (text, time) => drawn(content(next), { time, before: content(start) }).find(text)
  const [from, half, to] = [0, .6, 3].map(time => at('#569', time))
  assert.ok(from.x < half.x && half.x < to.x)
  assert.ok(at('#566', 0).y > at('#566', 3).y)
  assert.equal(at('#566', 3).y, at('#569', 3).y)
})

test('nothing jumps while a lane gets more tasks', () => {
  const many = Array.from({ length: 8 }, (_, i) => ['#' + (100 + i), i % 2 ? 'Du' : 'CI']), all = many.map(([text]) => [text, 'Du'])
  let last
  for (let step = 0; step <= 400; step++) {
    const { find } = drawn(content(all), { time: step / 200, before: content(many) }), places = many.map(([text]) => find(text))
    if (last) places.forEach(({ x, y }, i) => assert.ok(Math.hypot(x - last[i].x, y - last[i].y) < 24, `${i} at ${step / 200}`))
    last = places
  }
})

test('twelve tasks in one of five lanes stay inside of the card and can be read', () => {
  const names = ['Frank entscheidet', 'Automatische Prüfung', 'Unabhängiges Review', 'Wartet auf anderen PR', 'Fertig']
  const card = content(Array.from({ length: 12 }, () => ['Quantisierung im Labor selbst wählen', names[0], { note: 'wartet auf den Mac-Build' }]), { lanes: names })
  const { written } = drawn(card)
  assert.ok(written.length > 17)
  for (const { x, y, text, size, align } of written) {
    const wide = text.length * size / 2, left = align === 'right' ? x - wide : x
    assert.ok(left >= 129 && left + wide <= 1791 && y < 1000 && size >= 20, `${text} ${x} ${y} ${size}`)
  }
})

test('the figure points at a single task where it stands now', () => {
  const [ci, first, second] = entries(surface().context, content(start))
  assert.ok(ci.width < .35 && ci.x > first.x && second.y > first.y && second.x === first.x)
  const { find } = drawn(content(start), { focus: 2 })
  assert.ok(find('#564').alpha < find('#569').alpha)
})

test('the first tasks appear in their lanes instead of flying there', () => {
  const card = content(start), now = moment(), { context, written } = surface()
  now.set({ values: values(card), origins: origins(card), count: 3 }, 0)
  face(context, card, now.at(.7), 'de')
  assert.equal(written.find(({ text }) => text === '#564').x, drawn(card).find('#564').x)
})

test('a name in two lines and a note stay inside of their task', () => {
  const boxes = [], { context, written } = surface(), now = moment(), card = content([['Quantisierung im Labor selbst wählen', 'Du', { note: 'wartet auf den Mac-Build' }]])
  now.set({ values: values(card), origins: origins(card), count: 1 }, 0)
  context.roundRect = (x, y, width, height) => boxes.push({ y, height })
  face(context, card, now.at(30), 'de')
  const { y, height } = boxes.at(-1), lines = written.slice(-3)
  assert.ok(lines[0].y - lines[0].size * .8 > y + 6 && lines[2].y + lines[2].size * .25 < y + height - 6)
})
