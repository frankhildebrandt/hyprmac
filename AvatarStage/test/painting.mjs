/** Paints a card on the recording surface, and checks where its words and entries stand. */
import assert from 'node:assert/strict'
import { entries, face, origins, values } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { surface } from './surface.mjs'

/** The finished card, or how it looks at a time after it has taken the place of another one. record can replace methods of the context. */
export function painted(card, { time = 30, focus, shown, before, locale = 'de', record } = {}) {
  const now = moment(), { context, written, colours } = surface()
  const set = (next, at) => now.set({ values: values(next), origins: origins(next), count: entries(surface().context, next).length, focus, shown }, at)
  if (before) set(before, -30)
  set(card, 0)
  record?.(context)
  const blocks = face(context, card, now.at(time), locale)
  return { written, colours, blocks, words: written.map(({ text }) => text), find: text => written.find(entry => entry.text === text) }
}

/** The box around a written text, with the letters of the surface. */
export function boxOf({ text, x, y, size, align = 'left' }) {
  const width = text.length * size / 2, left = x - width * { left: 0, start: 0, center: .5, right: 1 }[align]
  return { left, right: left + width, top: y - size * .75, bottom: y }
}

/** Every text stands between the margins of the card, above the lowest line and at least in this size. */
export function assertReadable(written, least, lowest = 1000) {
  for (const entry of written) {
    const { left, right, bottom } = boxOf(entry)
    assert.ok(left >= 129 && right <= 1791 && bottom < lowest && entry.size >= least, JSON.stringify(entry))
  }
}

/** These entries lie inside of the card and do not cover each other. */
export function assertPlaced(areas) {
  areas.forEach((a, i) => {
    assert.ok(a.x - a.width / 2 >= 0 && a.x + a.width / 2 <= 1 && a.y - a.height / 2 >= 0 && a.y + a.height / 2 <= 1, JSON.stringify(a))
    for (const b of areas.slice(i + 1)) {
      assert.ok(Math.abs(a.x - b.x) >= (a.width + b.width) / 2 - 1e-6 || Math.abs(a.y - b.y) >= (a.height + b.height) / 2 - 1e-6, JSON.stringify([a, b]))
    }
  })
}
