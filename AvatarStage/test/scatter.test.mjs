import assert from 'node:assert/strict'
import { test } from 'node:test'
import { entries, face, origins, values } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { scaleOf } from '../src/cards/scale.mjs'
import { surface } from './surface.mjs'

const content = (points, series = ['Preis', 'Note']) => ({ title: 'Preis und Note', chart: { kind: 'scatter', series, values: points.map(([label, ...values]) => ({ label, values })) } })
const phones = content([['Alpha', 200, 3], ['Beta', 600, 4], ['Gamma', 1000, 1]])

/** Points are the only circles in the plot. The last ones that are drawn are not part of the legend. */
function drawn(card, { time = 30, focus, shown, before } = {}) {
  const now = moment(), { context, written } = surface(), circles = []
  const set = (next, at) => now.set({ values: values(next), origins: origins(next), count: next.chart.values.length, focus, shown }, at)
  if (before) set(before, -30)
  set(card, 0)
  context.arc = (x, y, radius) => circles.push({ x, y, radius })
  face(context, card, now.at(time), 'en')
  const visible = written.filter(({ alpha }) => alpha), of = text => visible.find(entry => entry.text === text)
  return { circles, written: visible, of, points: circles.slice(-card.chart.values.length) }
}

test('a point lies further to the right and higher, the larger its two values are', () => {
  const [alpha, beta, gamma] = drawn(phones).points
  assert.ok(alpha.x < beta.x && beta.x < gamma.x && beta.y < alpha.y && alpha.y < gamma.y)
  assert.ok(Math.abs(beta.x - alpha.x - (gamma.x - beta.x)) < .01)
})

test('both axes have their name and round marks', () => {
  const { of } = drawn(phones)
  for (const text of ['Preis →', '↑ Note', '200', '600', '1000', '2', '3', 'Alpha', 'Gamma']) assert.ok(of(text), text)
  assert.ok(of('200').x < of('600').x && of('2').y > of('3').y)
})

test('a third number is the area of the point', () => {
  const { points, of } = drawn(content([['A', 1, 1, 100], ['B', 2, 2, 25], ['C', 3, 1, 0]], ['x', 'y', 'Umsatz']))
  assert.ok(Math.abs(points.find(({ radius }) => radius > 40).radius / 2 - points.find(({ radius }) => radius > 20 && radius < 40).radius) < .01)
  assert.ok(points.every(({ radius }) => radius >= 8) && of('Umsatz'))
})

/** The box around a written text. */
const area = ({ text, x, y, size, align }) => {
  const width = text.length * size / 2, left = x - width * { left: 0, center: .5, right: 1 }[align]
  return { left, right: left + width, top: y - size * .75, bottom: y }
}
const meet = (a, b) => a.left < b.right && b.left < a.right && a.top < b.bottom && b.top < a.bottom

test('names never cover each other or a point, a crowded one is left out until it is chosen', () => {
  const crowd = content(Array.from({ length: 24 }, (_, i) => ['Gerät im Lager ' + (i + 10), 50 + 10 * Math.sin(i * 7) ** 9, 50 + 10 * Math.cos(i * 5) ** 9]))
  const { written, points } = drawn(crowd), names = written.filter(({ text }) => text.startsWith('Gerät'))
  assert.ok(names.length > 8 && names.length < 24, String(names.length))
  for (const [i, name] of names.entries()) {
    const own = area(name)
    assert.ok(own.left >= 130 && own.right <= 1791 && own.top > 200 && own.bottom < 1000)
    for (const other of names.slice(i + 1)) assert.ok(!meet(own, area(other)), `${name.text} ${other.text}`)
    for (const { x, y, radius } of points) assert.ok(!meet(own, { left: x - radius, right: x + radius, top: y - radius, bottom: y + radius }))
  }
  for (const { left } of names.map(area)) assert.ok(left >= 288)
  const missing = crowd.chart.values.findIndex(({ label }) => !names.some(({ text }) => text === label))
  assert.ok(drawn(crowd, { focus: missing + 1 }).of(crowd.chart.values[missing].label))
})

test('the chosen point tells both of its values at the axes', () => {
  const odd = content([['A', 213, 3.7], ['B', 640, 1.2], ['C', 900, 4.4]]), chosen = drawn(odd, { focus: 1 })
  assert.ok(!drawn(odd).of('213') && !drawn(odd).of('3.7'))
  assert.ok(Math.abs(chosen.of('213').x - chosen.points[0].x) < 1 && chosen.of('3.7'))
  assert.ok(drawn(content([['A', 1 / 3, 2 / 3], ['B', 2, 3]]), { focus: 1 }).of('0.33'))
})

test('nothing jumps while the points move to new values', () => {
  const next = content([['Alpha', 900, 1], ['Beta', 600, 40], ['Gamma', 4000, 2]])
  let last = drawn(next, { time: 0, before: phones })
  for (let step = 1; step <= 700; step++) {
    const now = drawn(next, { time: step / 400, before: phones })
    now.points.forEach(({ x, y }, i) => assert.ok(Math.hypot(x - last.points[i].x, y - last.points[i].y) < 16, `${i} at ${step / 400}`))
    for (const { text, x, y, alpha } of now.written) {
      const former = last.written.filter(entry => entry.text === text && entry.align).sort((a, b) => Math.hypot(a.x - x, a.y - y) - Math.hypot(b.x - x, b.y - y))[0]
      if (alpha > .35) assert.ok(former && Math.hypot(former.x - x, former.y - y) < 20, `${text} at ${step / 400}: ${x} ${y} ${alpha} ${former?.x} ${former?.y} ${former?.alpha}`)
    }
    last = now
  }
})

test('points appear one after the other at their place', () => {
  const { points, of } = drawn(phones, { shown: 2 })
  assert.ok(of('Alpha') && of('Beta') && !of('Gamma'))
  assert.equal(Math.round(points.at(-1).x), Math.round(drawn(phones).points[1].x))
})

test('the figure points at a point with its name', () => {
  const [first, second, third] = entries(surface().context, phones)
  assert.ok(first.x < second.x && second.x < third.x && second.y < first.y && first.width < .4 && first.width > .02)
})

test('a scale also works for equal, negative and tiny numbers', () => {
  for (const list of [[5, 5], [0, 0], [-3, -1], [.0001, .0004], [1e9, 4e9]]) {
    const { at, marks } = scaleOf(list, 0, 1000, 100), shown = marks()
    assert.ok(list.every(value => at(value) >= -1e-6 && at(value) <= 1000 + 1e-6))
    assert.ok(shown.length > 1 && shown.length < 24, `${list}: ${shown.length}`)
    assert.ok(shown.every(({ share }) => share > 0 && share <= 1.0001))
  }
})

const xs = ({ points }) => points.map(({ x }) => x)

test('years and other numbers that lie close together fill the axis', () => {
  const years = content([2019, 2021, 2023, 2025].map((year, i) => ['Y' + i, year, 101325 + i * 100]))
  const { points, of } = drawn(years)
  assert.ok(points.at(-1).x - points[0].x > 1200 && points[0].y - points.at(-1).y > 200)
  assert.ok(of('2019') || of('2020') || of('2021'))
})

test('points glide away from equal values, back to them, and past each other', () => {
  const flat = [['A', 0, 0], ['B', 0, 0], ['C', 0, 0]], wide = [['A', 10, 3], ['B', 40, 5], ['C', 90, 1]]
  for (const [before, next] of [[flat, wide], [wide, flat], [[['A', -2, 1], ['B', 3, 2]], [['A', 4, 1], ['B', -1, 2]]]]) {
    let last
    for (let time = 0; time < 1.8; time += 1 / 400) {
      const now = xs(drawn(content(next), { time, before: content(before) }))
      if (last) now.forEach((x, i) => assert.ok(Math.abs(x - last[i]) < 24, `${before} ${time}: ${last[i]} ${x}`))
      last = now
    }
  }
})

test('below a long heading a larger value still stands clearly higher', () => {
  const full = { ...content([['A', 1, 1, 5], ['B', 2, 2, 9], ['C', 3, 3, 2]], ['x', 'y', 'z']), label: 'Vertrieb', title: 'Warum lange Wartezeiten die Zufriedenheit unserer Kunden senken', lead: 'Drei Bereiche zeigen über das ganze Jahr hinweg dasselbe Bild, und zwar unabhängig von der Größe der Teams und vom Ort.', text: 'Wer lange wartet, ist unzufrieden, auch wenn am Ende alles stimmt und der Preis niedriger ist als bei allen anderen.' }
  const ys = drawn(full).points.map(({ y }) => y).sort((a, b) => b - a), { of, points } = drawn(full)
  assert.ok(ys[0] - ys[2] > 90, ys.join())
  assert.ok(points.every(({ y, radius }) => y - radius > of('↑ y').y && y + radius < of('x →').y))
})

test('the chosen point tells small numbers exactly and large ones short', () => {
  assert.ok(drawn(content([['A', .0012, .0003], ['B', .0045, .0007]]), { focus: 1 }).of('0.0012'))
  assert.ok(drawn(content([['A', 1500000000, 49], ['B', 4e12, 80]]), { focus: 1 }).of('1.5B'))
  assert.ok(drawn(content([['A', 1, 49], ['B', 4, 80]]), { focus: 1 }).of('49'))
})

test('new values on the way continue from the visible plot', () => {
  const lists = [[[10, 3, 5], [40, 5, 9], [90, 1, 1]], [[500, 2, 1], [20, 8, 4], [30, 3, 7]], [[7, 7, 7], [7, 7, 7], [7, 7, 7]], [[-5, 2, 0], [3, 90, 2], [4, 1, 6]]]
  const cards = lists.map(list => content(list.map((entry, i) => ['ABC'[i], ...entry]), ['x', 'y', 'z']))
  for (let early = .1; early < 1.4; early += .1) {
    const now = moment(), set = (card, at) => now.set({ values: values(card), origins: origins(card), count: 3 }, at)
    const seen = (card, at) => {
      const { context, written } = surface(), circles = []
      context.arc = (x, y, radius) => circles.push([x, y, radius])
      face(context, card, now.at(at), 'en')
      return { points: circles.slice(-3).sort((a, b) => a[2] - b[2]), names: written.filter(({ text }) => /^[ABC]$/.test(text)) }
    }
    set(cards[0], -30)
    cards.slice(1).forEach((card, k) => {
      const before = k && seen(cards[k], k * early)
      set(card, k * early)
      if (!before) return
      const after = seen(card, k * early)
      after.points.flat().forEach((place, i) => assert.ok(Math.abs(place - before.points.flat()[i]) < 2, `${i} at ${k} times ${early}: ${before.points.flat()[i]} ${place}`))
      after.names.forEach(({ x, y, alpha }, i) => assert.ok(alpha < .03 || Math.hypot(x - before.names[i].x, y - before.names[i].y) < 3 && Math.abs(alpha - before.names[i].alpha) < .03, `name ${i} at ${k} times ${early}: ${before.names[i].alpha} ${alpha}`))
    })
  }
})
