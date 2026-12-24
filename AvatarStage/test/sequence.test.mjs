import assert from 'node:assert/strict'
import { test } from 'node:test'
import { entries } from '../src/cards/face.mjs'
import { ratings } from '../src/cards/style.mjs'
import { assertReadable, boxOf, painted } from './painting.mjs'
import { surface } from './surface.mjs'

const actors = ['App', 'Anmeldung', 'API']
const messages = [
  { from: 'App', to: 'Anmeldung', text: 'Token holen', reply: false }, { from: 'Anmeldung', to: 'App', text: 'Token', reply: true },
  { from: 'App', to: 'API', text: 'Liste lesen', reply: false }, { from: 'API', to: 'API', text: 'Rechte prüfen', reply: false },
]
const content = next => ({ title: 'Zugang', sequence: { actors, messages, ...next } })

function drawn(card, options) {
  const dashes = [], record = context => { context.setLineDash = dash => dashes.push(dash.length) }
  return { dashes, ...painted(card, { ...options, record }) }
}

test('actors stand side by side and messages below each other in their order', () => {
  const { find, words } = drawn(content()), places = entries(surface().context, content())
  assert.ok(find('App').x < find('Anmeldung').x && find('Anmeldung').x < find('API').x)
  assert.ok(find('Token holen').y < find('Token').y && find('Token').y < find('Liste lesen').y)
  for (const number of ['1', '2', '3', '4']) assert.ok(words.includes(number))
  places.forEach(({ y, height }, i) => assert.ok(!i || places[i - 1].y + places[i - 1].height / 2 <= y - height / 2 + 1e-6))
})

test('words stand in the middle of their arrow, and a reply is dashed', () => {
  const { find, dashes } = drawn(content())
  assert.ok(Math.abs(find('Token holen').x - (find('App').x + find('Anmeldung').x) / 2) < 30)
  assert.equal(dashes.filter(Boolean).length, 1 + actors.length)
})

test('messages appear one after the other', () => {
  const { words } = drawn(content(), { shown: 2 })
  assert.ok(words.includes('Token holen') && words.includes('Token') && !words.includes('Liste lesen') && words.includes('API'))
  const { find } = drawn(content(), { focus: 3 })
  assert.ok(find('Token holen').alpha < find('Liste lesen').alpha)
})

test('a rating colours its message', () => {
  assert.ok(drawn(content({ messages: [{ ...messages[0], rating: 'bad' }] })).colours.includes(ratings.bad))
  assert.ok(!drawn(content()).colours.includes(ratings.bad))
})

test('words that are longer than their arrow keep clear of its number', () => {
  const text = 'Kurzlebiges Zugriffstoken erneuern', six = ['a', 'b', 'c', 'd', 'e', 'f']
  for (const [from, to] of [['a', 'b'], ['b', 'a'], ['e', 'f'], ['f', 'e'], ['c', 'd']]) {
    const { find } = drawn(content({ actors: six, messages: Array.from({ length: 16 }, () => ({ from, to, text, reply: false })) })), words = find(text), number = find('1')
    const { left, right } = boxOf(words)
    assert.ok(left > number.x + 13 || right < number.x - 13, `${from} to ${to}`)
    assert.ok(left >= 129 && right <= 1791, `${from} to ${to}`)
  }
})

test('sixteen messages between six systems can be read', () => {
  const many = ['Browser der Kundin', 'Anmeldung', 'Verzeichnisdienst', 'API', 'Datenbank', 'Warteschlange der Post']
  const { written } = drawn(content({ actors: many, messages: Array.from({ length: 16 }, (_, i) => ({ from: many[i % 6], to: many[(i * 5 + 1) % 6], text: 'Kurzlebiges Zugriffstoken jetzt erneuern', reply: false })) }))
  assert.ok(written.length >= 38)
  assertReadable(written, 18)
})
