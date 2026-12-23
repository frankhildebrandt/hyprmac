import assert from 'node:assert/strict'
import { test } from 'node:test'
import { card } from '../src/cards/card.mjs'
import { entries, face, values } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { ratings } from '../src/cards/rating.mjs'
import { surface } from './surface.mjs'

const tiles = [
  { label: 'Besuche', value: 1280, trend: 12.5, rating: 'good', history: [3, 5, 4, 8] },
  { label: 'Fehler', value: .4, unit: '%', rating: 'bad' }, { label: 'Antwortzeit', value: 82, unit: 'ms', trend: -4 },
]
const steps = [{ text: 'Bauen', state: 'done', note: '2 min' }, { text: 'Testen', state: 'active' }, { text: 'Freigeben', state: 'open' }]
const columns = [{ title: 'Vorher', rating: 'bad', items: [{ text: 'Alles von Hand' }, { text: 'Drei Werkzeuge' }] }, { title: 'Nachher', rating: 'good', items: [{ text: 'Ein Befehl' }] }]
const contents = { tiles, steps, columns }

function shown(content, time = 30) {
  const now = moment(), { context, written } = surface()
  now.set({ values: values(content), count: 9 }, 0)
  face(context, content, now.at(time), 'de')
  return written
}
const words = written => written.map(({ text }) => text).join(' ')

test('tiles show their value, unit and trend', () => {
  assert.match(words(shown({ title: 'Heute', tiles })), /Heute.*12,5.*Besuche.*1\.280.*Fehler.*0,4.*%.*4.*Antwortzeit.*82.*ms/)
})

test('steps show their texts and notes, columns all of their points', () => {
  assert.match(words(shown({ steps })), /Bauen.*2 min.*Testen.*Freigeben/)
  assert.match(words(shown({ columns })), /Vorher.*Alles von Hand.*Drei Werkzeuge.*Nachher.*Ein Befehl/)
})

test('every tile, step and column has a place of its own on the card, also beside a picture', () => {
  const picture = { picture: '/slides/a.png', image: { width: 900, height: 1200 } }
  for (const [name, list] of Object.entries(contents)) for (const beside of [{}, picture]) for (let count = 1; count <= list.length; count++) {
    const areas = entries(surface().context, { title: 'x', text: 'y', [name]: list.slice(0, count), ...beside })
    assert.equal(areas.length, count)
    for (const { x, y, width, height } of areas) {
      assert.ok(x - width / 2 >= 0 && x + width / 2 <= 1 && y - height / 2 >= 0 && y + height / 2 <= 1, name + JSON.stringify(areas))
    }
    const apart = (a, b) => Math.abs(a.x - b.x) >= (a.width + b.width) / 2 - 1e-6 || Math.abs(a.y - b.y) >= (a.height + b.height) / 2 - 1e-6
    for (let i = 1; i < count; i++) assert.ok(apart(areas[i - 1], areas[i]), name)
  }
})

test('a longer history glides on without mixing up the tiles', () => {
  const before = values({ tiles }), after = values({ tiles: [{ ...tiles[0], history: [3, 5, 4, 8, 9] }, ...tiles.slice(1)] })
  assert.equal(before.length, after.length)
  assert.deepEqual(before.slice(0, 3), [1280, .4, 82])
  assert.equal(after.filter((value, i) => value !== before[i]).length > 0, true)
})

test('a step in progress keeps its card alive with few pictures', () => {
  const { context } = surface()
  let painted = 0
  const create = () => card(() => ({ ...context.canvas, getContext: () => context }), () => { painted++ })
  const paintedIn = content => {
    const live = create()
    live.set({ card: content }, 0)
    live.draw(20)
    painted = 0
    for (let i = 1; i <= 60; i++) live.draw(20 + i / 60)
    return painted
  }
  assert.ok(paintedIn({ steps }) >= 8 && painted <= 16, 'painted ' + painted)
  assert.equal(paintedIn({ steps: steps.map(step => ({ ...step, state: 'done' })) }), 0)
})

test('a new caption comes in while the rest of the card stays', () => {
  const now = moment()
  now.set({ values: [1], count: 1, caption: 'Stand 12:04' }, 0)
  assert.equal(now.at(20).caption, 1)
  now.set({ values: [1], count: 1, caption: 'Stand 12:05' }, 20)
  assert.ok(now.at(20.1).caption < .5 && now.at(20.1).enter(0) === 1 && now.at(20.1).arrival(0) === 1)
  assert.equal(now.at(22).caption, 1)
})

test('few points of a comparison are larger and spread over the column', () => {
  const both = names => ['A', 'B'].map(title => ({ title, items: names.map(text => ({ text })) }))
  const points = items => shown({ columns: both(items) }).filter(({ text }) => items.includes(text)).slice(0, items.length)
  const few = points(['eins', 'zwei']), many = points(['eins', 'zwei', 'drei', 'vier', 'fünf', 'sechs'])
  assert.ok(few[0].size > many[0].size * 1.3)
  assert.ok(few[1].y - few[0].y > (many[1].y - many[0].y) * 1.8)
})

test('every point of a comparison shows its own rating', () => {
  const now = moment(), { context, colours } = surface()
  now.set({ values: [], count: 2 }, 0)
  face(context, { columns: [{ items: [{ text: 'schnell', rating: 'good' }] }, { items: [{ text: 'teuer', rating: 'bad' }] }] }, now.at(30), 'de')
  assert.ok(colours.includes(ratings.good) && colours.includes(ratings.bad))
})

test('a step leaves its old state with the sign and colour of that state', () => {
  const seals = (from, to, time) => {
    const now = moment(), { context, colours } = surface()
    const steps = state => [{ text: 'a', state }]
    now.set({ values: values({ steps: steps(from) }), count: 1 }, 0)
    now.set({ values: values({ steps: steps(to) }), count: 1 }, 10)
    face(context, { steps: steps(to) }, now.at(time), 'de')
    return Object.keys(ratings).filter(name => colours.includes(ratings[name]))
  }
  assert.deepEqual(seals('failed', 'active', 10.3), ['bad'])
  assert.deepEqual(seals('done', 'open', 10.3), ['good'])
  assert.deepEqual([seals('failed', 'done', 10.2), seals('failed', 'done', 20)], [['bad'], ['good']])
  assert.deepEqual([seals('failed', 'active', 20), seals('done', 'open', 20)], [[], []])
})
