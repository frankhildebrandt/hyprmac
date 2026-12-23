import assert from 'node:assert/strict'
import { test } from 'node:test'
import { entries, face, origins, values } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { surface } from './surface.mjs'

const content = (list, more) => ({ title: 'Vom Besuch zum Kauf', chart: { kind: 'funnel', values: list.map((value, i) => ({ label: 'Stufe ' + (i + 1), value })), ...more } })
const shop = content([1000, 400, 100])

/** The bars are the only shapes with round corners. */
function drawn(card, { time = 30, focus, before, locale = 'en' } = {}) {
  const now = moment(), { context, written } = surface(), bars = []
  const set = (next, at) => now.set({ values: values(next), origins: origins(next), count: next.chart.values.length, focus }, at)
  if (before) set(before, -30)
  set(card, 0)
  context.roundRect = (x, y, width, height) => bars.push({ x, y, width, height })
  face(context, card, now.at(time), locale)
  return { bars, written, words: written.map(({ text }) => text) }
}

test('every step is a bar as wide as its value, one below the other around the same middle', () => {
  const { bars } = drawn(shop), middle = ({ x, width }) => x + width / 2
  assert.deepEqual(bars.map(({ width }) => Math.round(1000 * width / bars[0].width)), [1000, 400, 100])
  assert.ok(bars.every(bar => Math.abs(middle(bar) - middle(bars[0])) < .01))
  assert.ok(bars[1].y > bars[0].y + bars[0].height && bars[2].y > bars[1].y + bars[1].height)
})

test('between two steps stands which share goes on', () => {
  const { bars, written } = drawn(shop), share = written.find(({ text }) => text === '40 %')
  assert.ok(share.y > bars[0].y + bars[0].height && share.y < bars[1].y)
  assert.ok(written.some(({ text }) => text === '25 %') && written.filter(({ text }) => text.endsWith('%')).length === 2)
  assert.ok(drawn(content([10000, 30, 0, 0])).words.includes('0.3 %'))
  assert.equal(drawn(content([0, 0])).words.filter(text => text.endsWith('%')).length, 0)
})

test('amounts have their unit and everything stays inside of the card without covering each other', () => {
  const long = content([128000, 64000, 32000, 16000, 8000, 4000, 2000, 1], { unit: 'Bestellungen' })
  long.chart.values[3].label = 'Hat den Warenkorb wirklich geöffnet'
  const { bars, written } = drawn(long)
  assert.ok(written.some(({ text }) => text === '128,000') && written.filter(({ text }) => text === 'Bestellungen').length === 1)
  assert.ok(drawn(content([1000, 400], { unit: '€' })).words.includes('1,000 €'))
  for (const { x, width, height } of bars) assert.ok(x > 130 && x + width < 1790 && width >= 4 && height > 20)
  const areas = written.slice(1).map(({ text, x, y, size, align }) => {
    const width = text.length * size / 2, left = x - width * { left: 0, center: .5, right: 1 }[align]
    assert.ok(left >= 129 && left + width <= 1791 && y < 1000 && size >= 20, text)
    return { left, right: left + width, top: y - size * .75, bottom: y }
  })
  for (const [i, a] of areas.entries()) for (const b of areas.slice(i + 1)) {
    assert.ok(a.right <= b.left || b.right <= a.left || a.bottom <= b.top || b.bottom <= a.top)
  }
})

test('widths, amounts and shares glide to new values', () => {
  const next = content([1000, 800, 100]), at = time => drawn(next, { time, before: shop }).bars[1].width
  assert.ok(at(.1) < at(.6) && at(.6) < at(2))
  const words = drawn(next, { time: .6, before: shop }).words
  assert.ok(!words.includes('40 %') && !words.includes('80 %'), words.join())
})

test('the amounts are right from the first picture on, only the bars grow', () => {
  const { bars, words } = drawn(shop, { time: .8 })
  assert.ok(bars[0].width < drawn(shop).bars[0].width && words.includes('1,000'), words.join())
})

test('the figure points at a whole step', () => {
  const [first, second] = entries(surface().context, shop)
  assert.ok(first.width > .8 && second.y > first.y && first.x - first.width / 2 >= 0 && first.x + first.width / 2 <= 1)
})
