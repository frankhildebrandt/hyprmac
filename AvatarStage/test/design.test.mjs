import assert from 'node:assert/strict'
import { test } from 'node:test'
import { card } from '../src/cards/card.mjs'
import { contrast } from '../src/cards/colour.mjs'
import { paletteOf } from '../src/cards/palette.mjs'
import * as style from '../src/cards/style.mjs'
import { contents } from '../src/display/content.mjs'
import { surface } from './surface.mjs'

const white = { colors: ['#e30613'], background: ['#ffffff'] }

/** Paint a card at rest and record what lands on it. */
function painted(content, outfit) {
  const { context, ...seen } = surface(), shown = card(() => Object.assign(context.canvas, { getContext: () => context }))
  shown.set({ card: content, outfit }, 0)
  shown.draw(100)
  return seen
}

test('a design with one colour gets readable texts and enough colours for a chart', () => {
  for (const design of [white, { colors: ['#ffe600', '#003366'], background: ['#101820', '#203040'] }, { ...white, ink: '#eeeeee', soft: '#f4f4f4' }]) {
    const { ink, soft, ground, accent, further } = paletteOf(design)
    assert.ok(contrast(ink, ground) >= 7 && contrast(soft, ground) >= 4.5, JSON.stringify({ ink, soft }))
    assert.equal(accent, design.colors[0])
    assert.equal(new Set([accent, ...further]).size, 8)
    assert.deepEqual(further.slice(0, design.colors.length - 1), design.colors.slice(1))
  }
})

test('a design is worn only while its own card is painted', () => {
  const before = style.ink
  const seen = style.dressed(paletteOf(white), () => [style.ink, style.accent, style.over('#e30613'), style.legible('#ffe600')])
  assert.equal(style.ink, before)
  assert.notEqual(seen[0], before)
  assert.deepEqual(seen.slice(1, 3), ['#e30613', '#ffffff'])
  assert.ok(contrast(seen[3], '#ffffff') >= 3)
  assert.throws(() => style.dressed(paletteOf(white), () => { throw new Error('broken') }))
  assert.equal(style.ink, before)
})

test('the colours of the design win over the accent of a card', () => {
  const { colours } = painted({ title: 'a', accent: '#00ff00', chart: { kind: 'bars', values: [{ label: 'x', value: 3 }] } }, paletteOf(white))
  assert.ok(!colours.some(colour => String(colour).includes('#00ff00')))
})

test('the logo is large on an opening slide and stands below the content of the others', () => {
  const logo = { width: 400, height: 100 }, outfit = { ...paletteOf(white), logo, footer: 'Acme AG' }
  const [, x, y, wide, high] = painted({ title: 'Willkommen' }, outfit).pictures[0]
  assert.ok(x === style.margin && y < 200 && high > 80 && Math.abs(wide / high - 4) < 1e-9)
  const plan = painted({ title: 'Plan', items: ['a', 'b'] }, outfit), [, left, top, width, height] = plan.pictures[0]
  assert.ok(Math.abs(left + width - 1790) < 1e-9 && top > 990 && top + height < 1070)
  assert.ok(plan.written.some(({ text, y }) => text === 'Acme AG' && y > 985))
})

test('the logo makes way for a picture that fills the right side', () => {
  const outfit = { ...paletteOf(white), logo: { width: 100, height: 100 } }, { context, pictures } = surface()
  const shown = card(() => Object.assign(context.canvas, { getContext: () => context }))
  shown.set({ card: { title: 'a', text: 'b', items: ['c'], picture: '/a.png' }, image: { width: 100, height: 200 }, outfit }, 0)
  shown.draw(100)
  assert.equal(pictures.at(-1)[1], style.margin)
})

test('a card appears when its design has loaded', async () => {
  const worn = [], problems = []
  const createCard = () => ({ set: ({ outfit }) => worn.push(outfit), draw() {}, area() {}, dispose() {}, texture: {} })
  const slides = contents((source, error) => problems.push([source, error.message]), async () => { throw new Error('gone') }, createCard)
  slides.set({ source: 'card:1', card: { title: 'a' }, design: { ...white, logo: '/addons/acme/1/logo.svg' } })
  assert.equal(slides.ready(0), undefined)
  await slides.settled()
  assert.ok(slides.ready(1))
  assert.equal(worn[0].accent, '#e30613')
  assert.deepEqual(problems, [['/addons/acme/1/logo.svg', 'gone']], 'the talk goes on without the logo')
})

test('a block that steps back fades into the background of the design', () => {
  const { context } = surface(), shown = card(() => Object.assign(context.canvas, { getContext: () => context }))
  const chart = { kind: 'bars', solid: true, values: [{ label: 'x', value: 3 }, { label: 'y', value: 4 }] }
  shown.set({ card: { chart }, focus: 2, outfit: paletteOf(white) }, 0)
  shown.draw(100)
  const [far, near] = shown.blocks
  assert.deepEqual([near.colour, near.light, far.light], ['#e30613', 1, 1])
  assert.equal(far.colour, '#f18389')
})
