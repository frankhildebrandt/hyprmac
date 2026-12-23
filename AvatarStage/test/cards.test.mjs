import assert from 'node:assert/strict'
import { test } from 'node:test'
import { card } from '../src/cards/card.mjs'
import { entries, face } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { decimals, format } from '../src/cards/number.mjs'
import { fit, wrap } from '../src/cards/text.mjs'

/** A drawing surface that only records text. Every letter is half as wide as the font is high. */
function surface() {
  const written = []
  const context = new Proxy({ font: '', canvas: { width: 1920, height: 1080 } }, {
    get(target, name) {
      if (name === 'measureText') return text => ({ width: text.length * parseFloat(target.font.match(/(\d+)px/)[1]) / 2 })
      if (name === 'fillText') return (text, x, y) => written.push({ text, x, y, alpha: target.globalAlpha })
      if (/^create.*Gradient$/.test(name)) return () => ({ addColorStop() {} })
      return name in target ? target[name] : () => {}
    },
    set(target, name, value) { target[name] = value; return true },
  })
  return { context, written }
}
const chart = (kind, ...values) => ({
  title: 'Umsatz', chart: { kind, unit: 'Mio.', values: values.map((value, i) => ({ label: 'Q' + (i + 1), value })) },
})
const list = { title: 'Drei Schritte', items: ['Messen', 'Verstehen', 'Handeln'] }

test('text breaks between words and a long word keeps its own line', () => {
  const { context } = surface()
  context.font = '100px x'
  assert.deepEqual(wrap(context, 'one two three', 400), ['one two', 'three'])
  assert.deepEqual(wrap(context, 'a unbelievably b', 300), ['a', 'unbelievably', 'b'])
})

test('no word stands alone in the last line of a title', () => {
  const { lines } = fit(surface().context, 'one two three four five', { width: 950, lines: 2, size: 100, weight: 600 })
  assert.deepEqual(lines, ['one two three', 'four five'])
})

test('a number keeps its own decimals while it counts', () => {
  assert.deepEqual([decimals([4]), decimals([4.25, 3]), decimals([1 / 3])], [0, 2, 2])
  assert.equal(format(1234.5, 1, 'de'), '1.234,5')
})

test('new values move from the ones that are visible', () => {
  const now = moment()
  now.set({ values: [10, 20], count: 2 }, 0)
  assert.equal(now.at(0).value(0), 0)
  assert.equal(now.at(9).value(1), 20)
  now.set({ values: [30, 20], count: 2 }, 10)
  assert.equal(now.at(10).value(0), 10)
  assert.ok(now.at(10.4).value(0) > 10 && now.at(10.4).value(0) < 30)
  assert.equal(now.at(19).value(0), 30)
})

test('entries arrive one after the other, later ones when they are asked for', () => {
  const now = moment()
  now.set({ values: [], count: 3, shown: 1 }, 0)
  const early = now.at(9)
  assert.deepEqual([early.arrival(0), early.arrival(1)], [1, 0])
  now.set({ values: [], count: 3, shown: 3 }, 10)
  assert.equal(now.at(10).arrival(1), 0)
  assert.ok(now.at(10.4).arrival(1) > now.at(10.4).arrival(2))
  assert.deepEqual([0, 1, 2].map(now.at(15).arrival), [1, 1, 1])
  now.set({ values: [], count: 3, shown: 1 }, 20)
  assert.equal(now.at(20.1).arrival(0), 1)
  assert.equal(now.at(25).arrival(2), 0)
})

test('a chosen entry stays bright while the others step back', () => {
  const now = moment()
  now.set({ values: [], count: 3 }, 0)
  assert.equal(now.at(5).light(1), 1)
  now.set({ values: [], count: 3, focus: 2 }, 6)
  assert.equal(now.at(9).light(1), 1)
  assert.ok(now.at(9).light(0) < .5)
})

test('every entry has its place on the card without touching the next one', () => {
  const { context } = surface()
  for (const content of [list, chart('bars', 1, 5, 2, 9), chart('line', 3, 1, 4, 2, 8), chart('ring', 30, 50, 20)]) {
    const areas = entries(context, content)
    assert.equal(areas.length, (content.items ?? content.chart.values).length)
    for (const { x, y, width, height } of areas) {
      assert.ok(x - width / 2 >= 0 && x + width / 2 <= 1 && y - height / 2 >= 0 && y + height / 2 <= 1, JSON.stringify(areas))
    }
    const apart = (a, b) => Math.abs(a.x - b.x) >= (a.width + b.width) / 2 - 1e-6
      || Math.abs(a.y - b.y) >= (a.height + b.height) / 2 - 1e-6
    for (let i = 1; i < areas.length; i++) assert.ok(apart(areas[i - 1], areas[i]), JSON.stringify(areas))
  }
})

test('a finished card shows all of its text', () => {
  const show = content => {
    const { context, written } = surface(), now = moment()
    now.set({ values: content.chart?.values.map(entry => entry.value) ?? [content.number?.value ?? 0], count: 9 }, 0)
    face(context, content, now.at(30), 'de')
    return written.map(({ text }) => text).join(' ')
  }
  assert.match(show({ label: 'Heute', ...list }), /HEUTE.*Drei Schritte.*Messen.*Verstehen.*Handeln/)
  assert.match(show({ title: 'Nutzer', number: { value: 12500, unit: 'aktiv' }, text: 'Mehr als je zuvor' }), /Nutzer.*12\.500.*aktiv.*Mehr als je zuvor/)
  assert.match(show(chart('bars', 2.1, 4.3)), /Umsatz.*2,1.*4,3/)
  assert.match(show(chart('ring', 30, 70)), /30/)
})

test('negative values keep their bars and lines on the card', () => {
  const { context } = surface()
  for (const kind of ['bars', 'line']) for (const values of [[-3, 5], [-3, -1], [0, 0]]) {
    for (const { y, height } of entries(context, chart(kind, ...values))) {
      assert.ok(y - height / 2 >= 0 && y + height / 2 <= 1 && height > 0, kind + values)
    }
  }
})

test('a card is painted only while something moves', () => {
  const { context } = surface()
  let painted = 0
  const shown = card(() => ({ ...context.canvas, getContext: () => context }), () => { painted++ })
  shown.set({ card: list }, 0)
  for (const time of [0, 1, 2]) shown.draw(time)
  assert.equal(painted, 3)
  for (const time of [20, 21, 22]) shown.draw(time)
  assert.equal(painted, 4)
  shown.set({ card: list, focus: 1 }, 30)
  shown.draw(30.2)
  assert.equal(painted, 5)
})
