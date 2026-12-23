import assert from 'node:assert/strict'
import { test } from 'node:test'
import { entries, face, origins, values } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { surface } from './surface.mjs'

const content = (rows, more) => ({ title: 'Wann ist viel los?', chart: {
  kind: 'heatmap', unit: '%', series: rows[0].map((_, i) => `${i + 8} Uhr`), values: rows.map((values, i) => ({ label: 'Tag ' + (i + 1), values })), ...more,
} })
const week = content([[10, 40, 90], [20, 60, 30]])

/** The cells are the only filled shapes with round corners that have the height of a row. */
function drawn(card, { time = 30, focus, before } = {}) {
  const now = moment(), { context, written } = surface(), cells = []
  const set = (next, at) => now.set({ values: values(next), origins: origins(next), count: next.chart.values.length, focus }, at)
  if (before) set(before, -30)
  set(card, 0)
  context.roundRect = (x, y, width, height) => cells.push({ x, y, width, height, colour: context.fillStyle, alpha: context.globalAlpha })
  face(context, card, now.at(time), 'de')
  return { cells, written, words: written.map(({ text }) => text) }
}
const brightness = ({ colour }) => [1, 3, 5].reduce((sum, i) => sum + parseInt(colour.slice(i, i + 2), 16), 0)

test('every value is a cell in the row of its entry and the column of its series', () => {
  const { cells, words } = drawn(week)
  assert.equal(cells.length, 6)
  assert.ok(cells[0].y === cells[2].y && cells[3].y > cells[0].y && cells[0].x === cells[3].x && cells[1].x > cells[0].x)
  for (const text of ['Tag 1', 'Tag 2', '8 Uhr', '10 Uhr', '40', '90']) assert.ok(words.includes(text), text)
})

test('a higher value is brighter and the scale names both ends with the unit', () => {
  const { cells, words } = drawn(week), light = cells.map(brightness)
  assert.ok(light[2] > light[4] && light[4] > light[1] && light[1] > light[5] && light[5] > light[3] && light[3] > light[0])
  assert.ok(words.includes('10') && words.includes('90 %'), words.join())
})

test('equal values are a picture too', () => {
  for (const { colour } of drawn(content([[5, 5], [5, 5]])).cells) assert.match(colour, /^#[0-9a-f]{6}$/)
})

test('colours and amounts glide to new values', () => {
  const next = content([[10, 40, 90], [20, 60, 80]]), at = time => brightness(drawn(next, { time, before: week }).cells[5])
  assert.ok(at(.1) < at(.7) && at(.7) < at(2))
})

test('a day with many columns stays inside of the card and names only some of them', () => {
  const hours = content(Array.from({ length: 12 }, (_, d) => Array.from({ length: 24 }, (_, h) => d * h)), { series: Array.from({ length: 24 }, (_, h) => `${h}:00 Uhr`) })
  const { cells, written } = drawn(hours)
  assert.equal(cells.length, 288)
  for (const { x, y, width, height } of cells) assert.ok(x > 130 && x + width <= 1791 && y > 200 && y + height < 1000 && width > 20 && height > 20)
  const names = written.filter(({ text }) => text.endsWith('Uhr'))
  assert.ok(names.length > 3 && names.length < 24 && names.every(({ size }) => size >= 22))
  for (const [i, { x, text, size }] of names.entries()) if (i) assert.ok(x - names[i - 1].x >= text.length * size / 2)
})

test('the figure points at a whole row, and the others step back', () => {
  const [first, second] = entries(surface().context, week)
  assert.ok(first.width > .8 && second.y > first.y && first.x - first.width / 2 >= 0 && first.x + first.width / 2 <= 1)
  const { cells } = drawn(week, { focus: 2 })
  assert.ok(cells[0].alpha < cells[3].alpha && cells[3].alpha === 1)
})

test('every amount stands out from its cell', () => {
  const luminance = colour => [.2126, .7152, .0722].reduce((sum, share, i) => sum + share * (parseInt(colour.slice(1 + 2 * i, 3 + 2 * i), 16) / 255) ** 2.2, 0)
  const now = moment(), { context, colours } = surface(), steps = content([Array.from({ length: 24 }, (_, i) => i)])
  now.set({ values: values(steps), origins: origins(steps), count: 1 }, 0)
  face(context, steps, now.at(30), 'de')
  /** A cell and its amount take turns. */
  const last = colours.slice(-48).map(luminance)
  for (let i = 0; i < 24; i++) {
    const [low, high] = last.slice(2 * i, 2 * i + 2).sort((a, b) => a - b), contrast = (high + .05) / (low + .05)
    assert.ok(contrast > 3.8, `${i} ${contrast}`)
  }
})
