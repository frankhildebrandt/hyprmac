/** Cards at their limits: everything that the app accepts can be drawn and read. */
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { entries, face, origins, values } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { ratings } from '../src/cards/style.mjs'
import { surface } from './surface.mjs'

const words = count => 'Ein Satz mit vielen kurzen Worten, der so lange weitergeht, bis er seine Grenze erreicht hat. '.repeat(3).slice(0, count).trim()
const heavy = { label: 'Stand der Dinge', title: words(70), lead: words(150), text: words(150) }
const picture = { picture: '/a.png', image: { width: 1600, height: 900 } }

function drawn(card, { time = 30, before } = {}) {
  const now = moment(), { context, written, colours } = surface(), radii = []
  context.roundRect = (x, y, width, height, radius) => radii.push(radius)
  const set = (next, at) => now.set({ values: values(next), origins: origins(next), count: entries(context, next).length }, at)
  if (before) set(before, -30)
  set(card, 0)
  face(context, card, now.at(time), 'de')
  const extents = written.map(entry => {
    const wide = entry.text.length * entry.size / 2
    return { ...entry, left: entry.x - { left: 0, start: 0, center: wide / 2, right: wide }[entry.align ?? 'left'], wide }
  })
  return { extents, radii, colours, texts: written.map(({ text }) => text) }
}

const tasks = count => ({ board: { lanes: ['Du', 'Prüfung'], entries: Array.from({ length: count }, (_, i) => ({ text: `Aufgabe ${i}`, lane: 'Du' })) } })

test('a full lane can be drawn below long headings', () => {
  for (const extra of [{}, picture]) for (const count of [9, 12]) {
    const card = { ...heavy, ...extra, ...tasks(count) }, { extents, radii } = drawn(card)
    assert.ok(radii.every(radius => radius >= 0), `${radii}`)
    const lines = extents.filter(({ text }) => /^Aufgabe/.test(text)).map(({ y }) => y).sort((a, b) => a - b)
    assert.equal(lines.length, count)
    lines.slice(1).forEach((y, i) => assert.ok(y - lines[i] >= 20, `${y - lines[i]}`))
  }
})

test('sixteen rows and messages stay apart below long headings', () => {
  const list = Array.from({ length: 16 }, (_, i) => i)
  const matrix = { ...heavy, matrix: { columns: ['Tests'], rows: list.map(i => ({ text: `Zeile ${i}`, cells: ['yes'] })) } }
  const sequence = { ...heavy, sequence: { actors: ['App', 'API'], messages: list.map(i => ({ from: 'App', to: 'API', text: `Zeile ${i}` })) } }
  for (const card of [matrix, sequence]) {
    const lines = drawn(card).extents.filter(({ text }) => /^Zeile/.test(text)).map(({ y }) => y)
    assert.equal(lines.length, 16)
    lines.slice(1).forEach((y, i) => assert.ok(y - lines[i] >= 22, `${y - lines[i]}`))
  }
})

test('long words of a message stay inside of the card, wherever its actor stands', () => {
  const actors = ['App', 'Anmeldung', 'API'], text = 'Send back the short-lived token with all of its new rights'
  for (const extra of [{}, picture]) for (const from of actors) for (const to of actors) {
    const card = { title: 'Zugang', ...extra, sequence: { actors, messages: [{ from, to, text }] } }, right = extra.picture ? 1000 : 1791
    for (const { left, wide, text } of drawn(card).extents) assert.ok(left >= 129 && left + wide <= right, `${from} ${to} ${text} ${left} ${left + wide}`)
    if (!extra.picture) assert.ok(!drawn(card).texts.some(text => text.includes('…')))
  }
})

test('long questions and notes of decisions are complete', () => {
  for (const count of [1, 2, 3, 4, 5]) {
    const { texts } = drawn({ title: 'Offen', decisions: Array.from({ length: count }, () => ({ text: words(118), note: words(118), proposal: 'Ja' })) })
    assert.ok(!texts.some(text => text.includes('…')), `${count}: ${texts}`)
  }
  assert.ok(!drawn({ title: 'Offen', ...picture, decisions: [{ text: 'Wie lange läuft die alte Suche noch?', proposal: 'Ja', note: 'Danach geht es weiter' }] }).texts.some(text => text.includes('…')))
})

const change = (before, after, more) => ({ title: 'a', changes: [{ text: 'a', before, after, ...more }] })

test('a result glides from its last amount and never runs through absurd ones', () => {
  for (const [from, to] of [[change(100, 0), change(100, 5)], [change(0, 100), change(100, 100)], [change(0, 5), change(100, 5)], [change(100, 25), change(100, 5)]]) {
    for (let time = 0; time < 2; time += .05) {
      const result = drawn(to, { time, before: from }).texts.at(-1)
      assert.ok(!/∞|NaN/.test(result) && !(parseFloat(result.replaceAll('.', '').replace(',', '.')) > 100), `${time} ${result}`)
    }
  }
  const at = time => parseFloat(drawn(change(100, 5), { time, before: change(100, 25) }).texts.at(-1).replace(',', '.'))
  assert.ok(at(0) === 4 && at(.6) > 4 && at(.6) < 20 && at(3) === 20)
})

test('small amounts keep the digits that make their difference', () => {
  const { texts } = drawn(change(.004, .001, { unit: 's' }))
  assert.ok(texts.includes('0,004 s') && texts.includes('0,001 s') && texts.includes('4×'), `${texts}`)
  assert.equal(drawn(change(100, 100.04)).texts.at(-1), '0,04 %')
  assert.ok(!drawn(change(1e6, 1e6 + 1, { better: 'higher' })).colours.includes(ratings.good))
})
