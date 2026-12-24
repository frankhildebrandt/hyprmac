import assert from 'node:assert/strict'
import { test } from 'node:test'
import { entries, face, origins, values } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { ratings } from '../src/cards/style.mjs'
import { surface } from './surface.mjs'

const content = (rows, columns = ['Tests', 'Lab', 'Live']) => ({ title: 'Was ist geprüft?', matrix: { columns, rows: rows.map(([text, ...cells]) => ({ text, cells })) } })
const start = [['MCP nur mit Token', 'yes', 'open', 'open'], ['Gesperrte Netze', 'yes', 'partial', 'no']]

/** The signs are the only round shapes. */
function drawn(card, { time = 30, focus, before } = {}) {
  const now = moment(), { context, written } = surface(), discs = []
  const set = (next, at) => now.set({ values: values(next), origins: origins(next), count: next.matrix.rows.length, focus }, at)
  if (before) set(before, -30)
  set(card, 0)
  let place
  context.arc = (x, y, radius) => { place = { x, y, radius } }
  context.fill = () => place && discs.push({ ...place, colour: context.fillStyle, alpha: context.globalAlpha })
  context.stroke = () => place && discs.push({ ...place, ring: context.strokeStyle, alpha: context.globalAlpha })
  context.beginPath = () => { place = undefined }
  face(context, card, now.at(time), 'de')
  return { written, discs, words: written.map(({ text }) => text), find: text => written.find(entry => entry.text === text) }
}
const near = (disc, x) => Math.abs(disc.x - x) < 2

test('every row has its name and every column its heading above the signs', () => {
  const { find, discs } = drawn(content(start))
  assert.ok(find('Gesperrte Netze').y > find('MCP nur mit Token').y)
  for (const name of ['Tests', 'Lab', 'Live']) {
    const { x, y, align } = find(name)
    assert.equal(align, 'center')
    assert.ok(discs.some(disc => near(disc, x) && disc.y > y), name)
  }
})

test('every state has its own colour and its own shape', () => {
  const { discs, find } = drawn(content([['a', 'yes', 'partial', 'no', 'open']], ['w', 'x', 'y', 'z']))
  const at = name => discs.filter(disc => near(disc, find(name).x)), has = (name, colour) => at(name).some(({ colour: fill }) => fill?.startsWith(colour))
  assert.ok(has('w', ratings.good) && has('x', ratings.warning) && has('y', ratings.bad))
  assert.ok(at('z').every(({ ring }) => ring) && at('z').length)
})

test('a new state takes the place of the old one', () => {
  const before = content([['a', 'open']], ['x']), after = content([['a', 'yes']], ['x'])
  const isGreen = time => drawn(after, { time, before }).discs.some(({ colour }) => colour?.startsWith(ratings.good))
  assert.ok(!isGreen(.1) && isGreen(2))
  assert.ok(!drawn(after, { time: 2, before }).discs.some(({ ring }) => ring))
})

test('sixteen rows with eight columns stay inside of the card and can be read', () => {
  const columns = Array.from({ length: 8 }, (_, i) => 'Plattform ' + (i + 1)), kinds = ['yes', 'partial', 'no', 'open', 'none']
  const { written, discs } = drawn(content(Array.from({ length: 16 }, (_, i) => ['Quantisierung selbst wählen ' + i, ...columns.map((_, k) => kinds[(i + k) % 5])]), columns))
  assert.ok(written.length >= 25 && discs.length > 100)
  for (const { x, y, text, size, align } of written) {
    const wide = text.length * size / 2, left = align === 'center' ? x - wide / 2 : x
    assert.ok(left >= 129 && left + wide <= 1791 && y < 1000 && size >= 20, `${text} ${x} ${y} ${size}`)
  }
  for (const { x, y, radius } of discs) assert.ok(x + radius < 1791 && y + radius < 985 && radius >= 8)
})

test('the figure points at a whole row, and the others step back', () => {
  const [first, second] = entries(surface().context, content(start))
  assert.ok(first.width > .8 && second.y > first.y)
  const { find } = drawn(content(start), { focus: 2 })
  assert.ok(find('MCP nur mit Token').alpha < find('Gesperrte Netze').alpha)
})
