import assert from 'node:assert/strict'
import { test } from 'node:test'
import { entries, face, origins, values } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { surface } from './surface.mjs'

const content = (changes, more) => ({ title: 'Vom Umsatz zum Gewinn', chart: {
  kind: 'waterfall', solid: true, unit: 'Mio. €', values: changes.map(([label, value, total]) => ({ label, value, total })), ...more,
} })
const profit = content([['Umsatz', 100], ['Material', -60], ['Zuschuss', 20], ['Gewinn', 60, true]])

/** The blocks are the places of the painted bars. */
function drawn(card, { time = 30, focus, before } = {}) {
  const now = moment(), { context, written } = surface()
  const set = (next, at) => now.set({ values: values(next), origins: origins(next), count: next.chart.values.length, focus }, at)
  if (before) set(before, -30)
  set(card, 0)
  return { bars: face(context, card, now.at(time), 'de'), written, words: written.map(({ text }) => text) }
}
const near = (a, b) => assert.ok(Math.abs(a - b) < 1, `${a} ${b}`)
const ends = ({ y, height }) => [y, y + height]

test('every change begins where the last one ended and a total stands on the ground', () => {
  const [sales, material, grant, gain] = drawn(profit).bars.map(ends)
  near(material[0], sales[0])
  near(grant[1], material[1])
  near(gain[0], grant[0])
  near(gain[1], sales[1])
  assert.ok(material[1] < sales[1] - 20)
})

test('gains, losses and totals have their own colours', () => {
  const [sales, material, grant, gain] = drawn(profit).bars.map(({ colour }) => colour)
  assert.equal(new Set([sales, material, grant]).size, 3)
  assert.equal(sales, gain)
})

test('a change shows its sign, the first amount and a total do not', () => {
  const { words } = drawn(profit)
  for (const text of ['100', '-60', '+20', '60', 'Umsatz', 'Gewinn', 'Mio. €']) assert.ok(words.includes(text), text)
})

test('the bars stay together while the amounts change', () => {
  const next = content([['Umsatz', 140], ['Material', -90], ['Zuschuss', -10], ['Gewinn', 40, true]])
  for (const time of [.2, .5, .8, 1.1]) {
    const [sales, material, grant, gain] = drawn(next, { time, before: profit }).bars.map(ends)
    near(material[0], sales[0])
    assert.ok(grant.some(end => Math.abs(end - material[1]) < 1), `${time}`)
    assert.ok(grant.some(end => Math.abs(end - gain[0]) < 1), `${time}`)
  }
})

test('a bar grows from the end of the one before it', () => {
  const [, material] = drawn(profit, { time: .95 }).bars, [, whole] = drawn(profit).bars
  near(material.y, whole.y)
  assert.ok(material.height < whole.height * .9 && material.height > 0)
})

test('a loss below zero stays inside of the card with its texts', () => {
  const { bars, written } = drawn(content([['Start', 20], ['Kosten', -50], ['Rest', -30, true]])), name = written.find(({ text }) => text === 'Rest')
  for (const bar of bars) assert.ok(bar.y > 200 && bar.y + bar.height < name.y - name.size, JSON.stringify(bar))
  const amounts = written.filter(({ text }) => text === '-30' || text === '-50')
  for (const { y, size } of amounts) assert.ok(y < name.y - name.size * .9 && y > 200, `${y} ${size} ${name.y}`)
})

test('every entry has a place of its own on the card', () => {
  const areas = entries(surface().context, profit)
  assert.equal(areas.length, 4)
  for (const [i, { x, width, y, height }] of areas.entries()) {
    assert.ok(x - width / 2 >= 0 && x + width / 2 <= 1 && y - height / 2 >= 0 && y + height / 2 <= 1)
    if (i) assert.ok(x > areas[i - 1].x)
  }
})

test('an amount that stays the same does not count while others change', () => {
  const next = content([['Umsatz', 100], ['Material', -95], ['Zuschuss', 20], ['Gewinn', 25, true]])
  for (const time of [.2, .4, .6, .8, 1]) assert.ok(drawn(next, { time, before: profit }).words.includes('+20'), `${time}`)
})

test('an amount does not jump when its bar sinks below zero', () => {
  const next = content([['Umsatz', 100], ['Material', -130], ['Zuschuss', 20], ['Gewinn', -10, true]])
  const heights = Array.from({ length: 800 }, (_, k) => drawn(next, { time: k / 400, before: profit }).written.at(-6).y)
  for (const [i, y] of heights.entries()) if (i) assert.ok(Math.abs(y - heights[i - 1]) < 8, `${i} ${heights[i - 1]} ${y}`)
})
