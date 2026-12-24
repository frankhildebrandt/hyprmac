import assert from 'node:assert/strict'
import { test } from 'node:test'
import { entries, values } from '../src/cards/face.mjs'
import { assertPlaced, boxOf, painted } from './painting.mjs'
import { surface } from './surface.mjs'

const chart = (kind, rows, more) => ({ title: 'Umsatz', chart: {
  kind, unit: 'Mio. €', series: ['Nord', 'Süd', 'West'].slice(0, rows[0].length), values: rows.map((values, i) => ({ label: 'Q' + (i + 1), values })), ...more,
} })
const rows = [[2, 3, 4], [5, 1, 3], [4, 4, 6]]
const every = [chart('bars', rows), chart('bars', rows, { stacked: true }), chart('line', rows), chart('line', rows, { stacked: true })]

const words = (...args) => painted(...args).words

test('every series has its name and every entry its label', () => {
  for (const content of every) for (const text of ['Nord', 'Süd', 'West', 'Q1', 'Q2', 'Q3', 'Mio. €']) assert.ok(words(content).includes(text), text)
})

test('bars side by side show their amounts, stacked ones also their sum', () => {
  assert.equal(words(every[0]).filter(text => text === '6').length, 1)
  for (const sum of ['9', '14']) assert.ok(words(every[1]).includes(sum) && !words(every[0]).includes(sum), sum)
})

test('the names of the series tell the amounts of the chosen entry', () => {
  for (const content of every.slice(2)) {
    assert.ok(!words(content).includes('5'))
    const chosen = words(content, { focus: 2 })
    for (const amount of ['5', '1', '3']) assert.ok(chosen.includes(amount), amount)
  }
})

test('every entry has a place of its own on the card', () => {
  for (const content of every) {
    const areas = entries(surface().context, content)
    assert.equal(areas.length, 3)
    assertPlaced(areas)
    areas.slice(1).forEach(({ x }, i) => assert.ok(x > areas[i].x))
  }
})

test('the scale of a stack reaches up to its highest sum', () => {
  assert.equal(Math.max(...values(every[1])), 14)
  assert.equal(Math.max(...values(every[0])), 6)
})

test('many entries and long names stay on the card', () => {
  const series = ['Ein sehr langer Name für eine Reihe mit Daten', 'Noch ein sehr langer Name für eine Reihe']
  const many = chart('line', Array.from({ length: 31 }, (_, i) => [i, 31 - i]), { series })
  for (const entry of painted(many, { focus: 31 }).written) {
    const { left, right } = boxOf(entry)
    assert.ok(left >= 0 && right <= 1920, entry.text)
  }
})

test('long amounts of the chosen entry stay before the next name', () => {
  const long = [1234567, 2345678, 3456789, 4567891, 5678912]
  for (const picture of [{}, { picture: '/a.png', image: { width: 900, height: 1200 } }]) {
    const content = { ...picture, chart: { kind: 'bars', series: ['Nord', 'Süd', 'West', 'Ost', 'Mitte'], values: [{ label: 'Q1', values: long }, { label: 'Q2', values: long }] } }
    const { written } = painted(content, { focus: 1 }), names = content.chart.series.map(name => written.find(({ text }) => text.startsWith(name.slice(0, 2))))
    const amounts = written.filter(({ y }) => Math.abs(y - names[0].y) < 14).filter(({ text }) => /^\d/.test(text))
    assert.ok(amounts.length >= 5)
    amounts.slice(0, 4).forEach(({ x, text, size }, i) => assert.ok(x + text.length * size / 2 < names[i + 1].x - 40, `${text} ends at ${x + text.length * size / 2}, ${names[i + 1].x}`))
  }
})

test('a part without a value leaves no trace in a stack', () => {
  const drawn = [], record = context => { context.roundRect = (x, y, width, height) => drawn.push({ width, height }) }
  painted(chart('bars', [[2, 0, 4], [0, 0, 0]], { stacked: true }), { record })
  assert.ok(drawn.every(({ height }) => height > 0), JSON.stringify(drawn))
  /** The legend has a square for every series. */
  assert.equal(drawn.filter(({ width }) => width !== 30).length, 2)
})
