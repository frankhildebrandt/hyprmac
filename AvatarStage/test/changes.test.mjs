import assert from 'node:assert/strict'
import { test } from 'node:test'
import { entries, face, origins, values } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { ratings } from '../src/cards/style.mjs'
import { surface } from './surface.mjs'

const content = (...changes) => ({ title: 'Schneller', changes })
const start = [{ text: 'Dashboard', before: 1520, after: 200, unit: 'ms', better: 'lower' }, { text: 'Build', before: 48, after: 6.4, unit: 's', better: 'lower' }]

/** The bars are the only shapes with round corners. */
function drawn(card, { time = 30, focus, before } = {}) {
  const now = moment(), { context, written, colours } = surface(), bars = []
  const set = (next, at) => now.set({ values: values(next), origins: origins(next), count: next.changes.length, focus }, at)
  if (before) set(before, -30)
  set(card, 0)
  context.roundRect = (x, y, width, height) => bars.push({ x, y, width, height })
  face(context, card, now.at(time), 'de')
  return { written, bars, colours, words: written.map(({ text }) => text), find: text => written.find(entry => entry.text === text) }
}

test('every measurement has its own scale, so that seconds do not hide milliseconds', () => {
  const { bars, words } = drawn(content(...start))
  assert.equal(bars.length, 4)
  assert.ok(Math.abs(bars[0].width - bars[2].width) < 1)
  assert.ok(Math.abs(bars[1].width / bars[0].width - 200 / 1520) < .01)
  for (const text of ['Dashboard', '1.520 ms', '200 ms', '48,0 s', '6,4 s', '7,6×', '7,5×']) assert.ok(words.includes(text), `${text}: ${words}`)
})

test('a small change is a share, a large one a factor', () => {
  const said = (before, after) => drawn(content({ text: 'a', before, after })).words.at(-1)
  assert.deepEqual([[100, 88], [100, 102.5], [10, 25], [2, 48], [5, 5], [8, 0]].map(pair => said(...pair)), ['12 %', '2,5 %', '2,5×', '24×', '0 %', '100 %'])
  assert.ok(!drawn(content({ text: 'a', before: 0, after: 4 })).words.some(text => /[×%∞]|NaN/.test(text)))
})

test('shares differ by points, because a share of a share misleads', () => {
  const said = (before, after) => drawn(content({ text: 'a', before, after, unit: '%' })).words.at(-1)
  assert.deepEqual([said(62, 94), said(94, 90.5), said(4, 40)], ['32', '3,5', '10×'])
})

test('the goal does not cross an amount', () => {
  const { bars, find } = drawn(content({ text: 'a', before: 1520, after: 200, unit: 'ms', goal: 250 })), goal = find('250 ms')
  assert.ok(find('200 ms').x > goal.x && find('200 ms').x < goal.x + 40 && bars[1].x + bars[1].width < goal.x)
})

test('better is green, worse is red, and without a direction neither', () => {
  const has = (change, colour) => drawn(content({ text: 'a', ...change })).colours.includes(colour)
  assert.ok(has({ before: 4, after: 2, better: 'lower' }, ratings.good) && has({ before: 4, after: 2, better: 'higher' }, ratings.bad))
  assert.ok(!has({ before: 4, after: 2 }, ratings.good) && !has({ before: 4, after: 2 }, ratings.bad))
})

test('a goal is part of the scale and says its amount', () => {
  const { bars, words } = drawn(content({ text: 'a', before: 40, after: 60, goal: 80, unit: 'fps' })), full = drawn(content({ text: 'a', before: 40, after: 80, unit: 'fps' }))
  assert.ok(words.includes('80 fps'))
  assert.ok(Math.abs(bars[1].width / full.bars[1].width - .75) < .01)
})

test('amounts and bars glide to a new measurement', () => {
  const next = content({ ...start[0], after: 760 }, start[1]), at = time => drawn(next, { time, before: content(...start) }).bars[1].width
  assert.ok(at(0) < at(.6) && at(.6) < at(3))
})

test('six measurements stay inside of the card and can be read', () => {
  const { written, bars } = drawn(content(...Array.from({ length: 6 }, () => ({ text: 'Liste der Geräte mit allen Filtern', before: 123456, after: 6543, goal: 9000, unit: 'Anfragen/s' }))))
  assert.ok(written.length >= 30 && bars.length === 12)
  for (const { x, y, text, size, align } of written) {
    const wide = text.length * size / 2, left = align === 'center' ? x - wide / 2 : align === 'right' ? x - wide : x
    assert.ok(left >= 129 && left + wide <= 1791 && y < 1000 && size >= 20, `${text} ${x} ${y} ${size}`)
  }
})

test('the figure points at a whole measurement, and the others step back', () => {
  const [first, second] = entries(surface().context, content(...start))
  assert.ok(first.width > .8 && second.y > first.y)
  const { find } = drawn(content(...start), { focus: 2 })
  assert.ok(find('Dashboard').alpha < find('Build').alpha)
})
