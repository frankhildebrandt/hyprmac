import assert from 'node:assert/strict'
import { test } from 'node:test'
import { dayOf, nameOf, ticks } from '../src/cards/dates.mjs'
import { entries, face, origins, values } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { separate } from '../src/cards/separate.mjs'
import { surface } from './surface.mjs'

const plan = { title: 'Der Umzug', timeline: { today: '2026-03-10', entries: [
  { text: 'Planung', from: '2026-01-12', to: '2026-02-13', state: 'done', note: '4 Wochen' },
  { text: 'Umzug der Daten', from: '2026-02', to: '2026-04-15', state: 'active' },
  { text: 'Alles läuft', from: '2026-05-01', state: 'open' },
] } }
const story = { title: 'Wie es begann', timeline: { entries: [
  { text: 'Gründung', from: '2019' }, { text: 'Erster Kunde', from: '2019-06' }, { text: 'Zweites Büro', from: '2023-02-14', note: 'Hamburg' }, { text: 'Heute', from: '2026' },
] } }

function shown(content, time = 30) {
  const now = moment(), { context, written } = surface()
  now.set({ values: values(content), origins: origins(content), count: content.timeline.entries.length }, 0)
  face(context, content, now.at(time), 'de')
  return written
}
const words = (...args) => shown(...args).map(({ text }) => text)

test('a date can be a day, a month or a year', () => {
  assert.deepEqual(['1970-01-02', '1970-02', '1971'].map(date => dayOf(date)), [1, 31, 365])
  assert.deepEqual(['1970-01-02', '1970-02', '1970'].map(date => dayOf(date, true)), [2, 59, 365])
  assert.deepEqual(['2026-03-14', '2026-03', '2026'].map(date => nameOf(date, 'de')), ['14. März 2026', 'März 2026', '2026'])
})

test('a scale has a few round dates, whatever its length', () => {
  for (const days of [3, 10, 40, 100, 300, 900, 3000, 20000]) {
    const list = ticks(20000, 20000 + days, 10, 'de')
    assert.ok(list.length >= 2 && list.length <= 10, `${list.length} for ${days}`)
    assert.ok(list.every(({ day }) => day >= 20000 && day <= 20000 + days) && list.every(({ text }, i) => !i || text !== list[i - 1].text), JSON.stringify(list))
  }
})

test('places stay near their wishes, apart from each other and between the ends', () => {
  const places = separate([{ wish: 9, size: 2 }, { wish: 9.5, size: 2 }, { wish: 10, size: 2 }], 0, 10)
  assert.deepEqual(places, [5, 7, 9])
  assert.deepEqual(separate([{ wish: 1, size: 1 }, { wish: 5, size: 1 }]), [1, 5])
})

test('a plan shows all of its texts, its months and today', () => {
  const text = words(plan)
  for (const word of ['Planung', '4 Wochen', 'Umzug der Daten', 'Alles läuft', 'heute']) assert.ok(text.includes(word), word)
  assert.ok(text.some(word => /^Feb/.test(word)))
})

test('dates without an end become a line of events', () => {
  const text = words(story)
  for (const word of ['Gründung', '2019', 'Juni 2019', 'Zweites Büro', '14. Feb. 2023', 'Hamburg']) assert.ok(text.includes(word), word + text)
})

test('words of an event stand at its date and its frame fits them', () => {
  const event = content => {
    const [area] = entries(surface().context, content), name = shown(content).find(({ text }) => text === 'Start')
    return { middle: area.x * 1920, x: name.x, width: area.width * 1920 }
  }
  const { middle, x, width } = event({ timeline: { entries: [{ text: 'Start', from: '2026-02-01' }, { text: 'Ziel', from: '2026-12-24' }] } })
  assert.ok(Math.abs(middle - x) < 1 && width < 500, JSON.stringify({ middle, x, width }))
  assert.ok(x < 500, 'a short word needs little room at the edge: ' + x)
})

test('today has room above the first row of a plan', () => {
  const written = shown(plan), find = word => written.find(({ text }) => text === word).y
  assert.ok(find('heute') - find('Der Umzug') > 70, JSON.stringify([find('heute'), find('Der Umzug')]))
})

test('every entry has a place of its own on the card', () => {
  const crowded = { timeline: { entries: Array.from({ length: 10 }, (_, i) => ({ text: 'Ereignis Nummer ' + i, from: `2026-01-${10 + i}` })) } }
  for (const content of [plan, story, crowded, { ...plan, picture: '/a.png', image: { width: 900, height: 1200 } }]) {
    const areas = entries(surface().context, content)
    areas.forEach((a, i) => {
      assert.ok(a.x - a.width / 2 >= 0 && a.x + a.width / 2 <= 1 && a.y - a.height / 2 >= 0 && a.y + a.height / 2 <= 1, JSON.stringify(a))
      for (const b of areas.slice(i + 1)) {
        assert.ok(Math.abs(a.x - b.x) >= (a.width + b.width) / 2 - 1e-6 || Math.abs(a.y - b.y) >= (a.height + b.height) / 2 - 1e-6, JSON.stringify([a, b]))
      }
    })
  }
})

test('a bar appears at its place and glides to a new date', () => {
  const now = moment(), first = values(plan)
  now.set({ values: first, origins: origins(plan), count: 3 }, 0)
  assert.equal(now.at(.1).value(0), first[0])
  now.set({ values: first.map(value => value + 10), count: 3 }, 20)
  assert.equal(now.at(20).value(0), first[0])
  assert.equal(now.at(30).value(0), first[0] + 10)
})
