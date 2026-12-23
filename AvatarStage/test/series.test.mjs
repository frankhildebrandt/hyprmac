import assert from 'node:assert/strict'
import { test } from 'node:test'
import { entries, face, values } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { surface } from './surface.mjs'

const chart = (kind, rows, more) => ({ title: 'Umsatz', chart: {
  kind, unit: 'Mio. €', series: ['Nord', 'Süd', 'West'].slice(0, rows[0].length), values: rows.map((values, i) => ({ label: 'Q' + (i + 1), values })), ...more,
} })
const rows = [[2, 3, 4], [5, 1, 3], [4, 4, 6]]
const every = [chart('bars', rows), chart('bars', rows, { stacked: true }), chart('line', rows), chart('line', rows, { stacked: true })]

function shown(content, { focus, time = 30 } = {}) {
  const now = moment(), { context, written } = surface()
  now.set({ values: values(content), count: content.chart.values.length, focus }, 0)
  face(context, content, now.at(time), 'de')
  return written
}
const words = (...args) => shown(...args).map(({ text }) => text)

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
    areas.forEach(({ x, y, width, height }, i) => {
      assert.ok(x - width / 2 >= 0 && x + width / 2 <= 1 && y - height / 2 >= 0 && y + height / 2 <= 1)
      if (i) assert.ok(x - areas[i - 1].x >= (width + areas[i - 1].width) / 2 - 1e-6)
    })
  }
})

test('the scale of a stack reaches up to its highest sum', () => {
  assert.equal(Math.max(...values(every[1])), 14)
  assert.equal(Math.max(...values(every[0])), 6)
})

test('many entries and long names stay on the card', () => {
  const many = { ...chart('line', Array.from({ length: 31 }, (_, i) => [i, 31 - i])) }
  many.chart.series = ['Ein sehr langer Name für eine Reihe mit Daten', 'Noch ein sehr langer Name für eine Reihe']
  for (const { text, x, align, size } of shown(many, { focus: 31 })) {
    const width = text.length * size / 2, left = align === 'center' ? x - width / 2 : align === 'right' ? x - width : x
    assert.ok(left >= 0 && left + width <= 1920, text)
  }
})
