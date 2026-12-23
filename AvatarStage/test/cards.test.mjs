import assert from 'node:assert/strict'
import { test } from 'node:test'
import { card } from '../src/cards/card.mjs'
import { entries, face } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { decimals, format } from '../src/cards/number.mjs'
import { glowing } from '../src/cards/style.mjs'
import { fit, wrap } from '../src/cards/text.mjs'
import { surface } from './surface.mjs'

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

test('a chosen entry stays bright while the others step back but can still be read', () => {
  const now = moment()
  now.set({ values: [], count: 3 }, 0)
  assert.equal(now.at(5).light(1), 1)
  now.set({ values: [], count: 3, focus: 2 }, 6)
  assert.equal(now.at(9).light(1), 1)
  const beside = now.at(9).light(0)
  assert.ok(beside >= .45 && beside <= .6)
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

test('the scale of a chart grows together with its highest value', () => {
  const now = moment(), start = [40, ...Array(9).fill(20)]
  now.set({ values: start, count: 10 }, 0)
  now.set({ values: [...start.slice(0, 9), 90], count: 10 }, 20)
  for (let time = 20; time < 23; time += .1) {
    const { range, value } = now.at(time)
    assert.ok(Math.abs((range.high - 40) / 50 - (value(9) - 20) / 70) < 1e-6, `${range.high} at ${time}`)
  }
})

test('a chart with many points is complete soon', () => {
  const now = moment()
  now.set({ values: Array(31).fill(1), count: 31 }, 0)
  assert.equal(now.at(3).arrival(30), 1)
})

test('no value leaves the scale, wherever the old and the new highest one stand', () => {
  const now = moment()
  now.set({ values: [10, 20, 30, 40, 50, 60, 70, 80, 100], count: 9 }, 0)
  now.set({ values: [50, 40, 30, 20, 10, 5, 5, 5, 5], count: 9 }, 20)
  for (let time = 20; time < 23; time += .1) {
    const { range, value } = now.at(time)
    for (let i = 0; i < 9; i++) assert.ok(value(i) <= range.high + 1e-9, `${value(i)} of ${range.high}`)
  }
})

test('new values do not interrupt the way to a chosen entry', () => {
  const now = moment()
  now.set({ values: [1, 2], count: 2 }, 0)
  now.set({ values: [1, 2], count: 2, focus: 1 }, 10)
  const before = [now.at(10.2).chosen(0), now.at(10.2).light(1)]
  now.set({ values: [3, 2], count: 2, focus: 1 }, 10.2)
  assert.deepEqual([now.at(10.2).chosen(0), now.at(10.2).light(1)], before)
  assert.deepEqual([now.at(15).chosen(0), now.at(15).light(1)], [1, .5])
})

test('a line break in the text stays where there is room for it', () => {
  const limits = { width: 2000, size: 100, weight: 600 }
  assert.deepEqual(fit(surface().context, 'one two\nthree', { ...limits, lines: 3 }).lines, ['one two', 'three'])
  assert.deepEqual(fit(surface().context, 'one two\nthree', limits).lines, ['one two three'])
})

function painting(content, time) {
  const drawing = surface(), now = moment()
  now.set({ values: [], count: content.items?.length ?? 0 }, 0)
  face(drawing.context, content, now.at(time), 'en')
  return drawing
}
/** What stands on the finished card. */
const painted = content => painting(content, 60).written

test('points of equal rank have no numbers, one size and the introduction above them', () => {
  const words = painted({ ...list, items: ['Short', 'A point with so many words that it only fits into its line when it is smaller than the others', 'Last'], bullets: true, lead: 'We begin' })
  assert.ok(!words.some(({ text }) => /^[1-3]$/.test(text)))
  const place = text => words.find(line => line.text === text)
  assert.ok(place('Drei Schritte').y < place('We begin').y && place('We begin').y < place('Short').y)
  assert.equal(place('Short').size, place('Last').size)
  const long = words.find(({ text }) => text.startsWith('A point'))
  assert.ok(place('Short').size < 84 && place('Short').size <= long.size * 1.5)
  assert.ok(painted(list).some(({ text }) => text === '3'))
})

test('eight points and a very long title stay complete', () => {
  const title = 'What we learned in nine months about working together, patience, breaks and very different experience'
  const words = painted({ title, items: Array.from({ length: 8 }, (_, i) => 'Point ' + i) })
  assert.ok(!words.some(({ text }) => text.includes('…')), JSON.stringify(words))
  assert.ok(words.every(({ y }) => y < 1080))
})

test('the author of a quote stands smaller below the words', () => {
  const words = painted({ text: 'Two people see it.\n— Mara, team lead' })
  const [quote, author] = ['Two people see it.', '— Mara, team lead'].map(text => words.find(line => line.text === text))
  assert.ok(author.y > quote.y && author.size < quote.size * .6)
  assert.ok(words.every(({ y }) => y > 0 && y < 1080))
  const long = painted({ text: 'word '.repeat(23) + '\n— ' + 'name '.repeat(16) })
  assert.ok(long.every(({ y, size }) => y - size * .8 > 40 && y < 1040), JSON.stringify(long))
  assert.equal(painted({ title: 'Plan', text: 'First\n— second' }).filter(({ size }) => size === 78).length, 2)
})

test('a line break gives way before a word is lost', () => {
  const text = 'one two three four five six seven eight\nnine', limits = { width: 1000, lines: 2, size: 54, least: 38 }
  const { lines, isCut } = fit(surface().context, 'word '.repeat(19) + '\nend', limits)
  assert.ok(!isCut && lines.at(-1).endsWith('end'))
  assert.equal(fit(surface().context, text, { ...limits, width: 2000 }).lines.at(-1), 'nine')
})

test('a crowded card takes room from its headings before its points become too small', () => {
  const long = (letter, count) => (letter.repeat(9) + ' ').repeat(count / 10).trim(), rest = { title: long('t', 60), lead: long('l', 120), text: long('c', 60) }
  const point = text => text.startsWith('ppp')
  const items = painted({ ...rest, items: Array(8).fill(long('p', 60)) }).filter(({ text }) => point(text))
  assert.ok(items.every(({ size }) => size >= 32), JSON.stringify(items[0]))
  const columns = Array(3).fill({ items: Array(6).fill({ text: long('p', 40) }) })
  const { context, written } = surface(), now = moment()
  now.set({ values: [], count: 3 }, 0)
  face(context, { ...rest, columns }, now.at(60), 'en')
  assert.ok(written.filter(({ text }) => point(text)).every(({ size }) => size >= 21), JSON.stringify(written.at(-1)))
})

test('a shining part takes its opacity from its colour, because WebKit forgets the other one', () => {
  const { context, colours } = surface(), shares = []
  context.globalAlpha = .5
  glowing(context, '#46d6ff', 20, faint => {
    shares.push(context.globalAlpha)
    context.fillStyle = faint('#ffffff')
    context.fillStyle = faint('#ffffff', .5)
  })
  assert.deepEqual([shares, context.globalAlpha], [[1], .5])
  assert.deepEqual(colours, [50, 25].map(share => `color-mix(in srgb, #ffffff ${share}%, transparent)`))
  const items = painting(list, .55).colours
  assert.ok(items.some(colour => /^color-mix\(in srgb, #46d6ff \d/.test(colour)), items.join())
})

/** WebKit paints a gradient white if it is almost transparent. */
test('nothing on a card is almost transparent, it is visible or gone', () => {
  const now = moment()
  now.set({ values: [1], count: 3 }, 0)
  for (let time = 0; time < 3; time += .0005) {
    const at = now.at(time)
    for (const share of [at.arrival(0), at.arrival(2), at.enter(1)]) assert.ok(share === 0 || share > 1e-4, `${time} ${share}`)
  }
})
