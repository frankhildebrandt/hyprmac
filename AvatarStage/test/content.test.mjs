import assert from 'node:assert/strict'
import { test } from 'node:test'
import { card } from '../src/cards/card.mjs'
import { entries, face } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { tokens } from '../src/cards/syntax.mjs'
import { isNumeric } from '../src/cards/table.mjs'
import { clock } from '../src/cards/timer.mjs'
import { surface } from './surface.mjs'

const table = { title: 'Umsatz', table: { columns: ['Team', '2025', '2026'], rows: [['Nord', '4,1', '5,6'], ['Süd', '3,0', '2,9']] } }
const code = { code: 'let name = "Axo" // hello\n\nprint(name)' }

function written(content, now = {}) {
  const { context, written } = surface(), shown = moment()
  shown.set({ values: [], count: 9 }, 0)
  face(context, content, { ...shown.at(30), ...now }, 'de')
  return written
}

test('a table puts its cells in columns and numbers to the right', () => {
  const cells = Object.fromEntries(written(table).map(entry => [entry.text, entry]))
  assert.equal(cells['4,1'].x, cells['3,0'].x)
  assert.equal(cells['4,1'].align, 'right')
  assert.equal(cells.Nord.align, 'left')
  assert.ok(cells.Nord.x < cells['4,1'].x && cells['4,1'].x < cells['5,6'].x && cells.Nord.y < cells['Süd'].y)
  assert.deepEqual(['4,1 Mio. €', '−3 %', '~12', 'Q1', 'Nord 4', '', '1.200'].map(isNumeric), [true, true, true, false, false, false, true])
})

test('source code gets its colours without knowing the language', () => {
  const kinds = line => tokens(line).filter(({ kind }) => kind).map(({ text, kind }) => [text, kind])
  assert.deepEqual(kinds('let name = "Axo // no" // hello'), [['let', 'word'], ['"Axo // no"', 'text'], ['// hello', 'note']])
  assert.deepEqual(kinds('  return x1 + 42 # ok'), [['return', 'word'], ['42', 'number'], ['# ok', 'note']])
  assert.deepEqual(kinds('color: "#ff0000"; i--'), [['"#ff0000"', 'text']])
  assert.equal(tokens('  a = b.c(1)').map(({ text }) => text).join(''), '  a = b.c(1)')
})

test('every row and every line has its own place on the card', () => {
  for (const content of [table, code]) {
    const areas = entries(surface().context, content)
    assert.equal(areas.length, content.table ? 2 : 3)
    for (const { x, y, width, height } of areas) {
      assert.ok(x - width / 2 >= 0 && x + width / 2 <= 1 && y - height / 2 >= 0 && y + height / 2 <= 1)
    }
    for (let i = 1; i < areas.length; i++) assert.ok(areas[i].y - areas[i - 1].y >= areas[i].height - 1e-6)
  }
})

test('a countdown reads like a clock and stops at zero', () => {
  assert.deepEqual([300, 299.2, 59.5, .4, 0, -20, 3725].map(clock), ['5:00', '5:00', '1:00', '0:01', '0:00', '0:00', '1:02:05'])
  assert.equal(written({ timer: { seconds: 300 } }, { remaining: 61 }).map(({ text }) => text).join(''), '1:01')
})

test('a running timer keeps its card alive until a moment after the end', () => {
  const { context } = surface(), seen = []
  const shown = card(() => ({ ...context.canvas, getContext: () => context }), (_, __, now) => seen.push(now.remaining))
  shown.set({ card: { timer: { seconds: 60 } }, ends: 60 }, 0)
  for (const time of [20, 20.001, 30, 50]) shown.draw(time)
  assert.deepEqual(seen.map(Math.round), [40, 30, 10])
  shown.set({ card: { timer: { seconds: 60 } }, ends: 90 }, 52)
  shown.draw(60)
  assert.equal(Math.round(seen.at(-1)), 30)
  for (const time of [100, 101, 102]) shown.draw(time)
  assert.equal(seen.length, 5)
})
