import assert from 'node:assert/strict'
import { test } from 'node:test'
import { face, origins, values } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { surface } from './surface.mjs'

const chart = (kind, list, more) => ({ title: 'Gewinn', chart: { kind, values: list.map((value, i) => ({ label: 'Tag ' + 'abcdef'[i], ...Array.isArray(value) ? { values: value } : { value } })), ...more } })

/** The amounts and the blocks in one picture of the way from one card to another. Without the first card it is an entrance. */
function picture(from, to, time) {
  const now = moment(), { context, written } = surface()
  const set = (card, at) => now.set({ values: values(card), origins: origins(card), count: card.chart.values.length }, at)
  if (from) set(from, -30)
  set(to, 0)
  const blocks = face(context, to, now.at(time), 'en')
  return { amounts: written.filter(({ text }) => /^-?[\d.,]+$/.test(text)), blocks }
}

/** Nothing moves or fades faster than this between two pictures that are a 400th of a second apart. */
const most = 8, fastest = .03
const near = (a, b, limit, about) => assert.ok(Math.abs(a - b) < limit, `${about}: ${a} ${b}`)

const series = { series: ['Nord', 'Süd'], solid: true }
for (const [name, from, to] of [
  ['bars', chart('bars', [3, 6, 4], { solid: true }), chart('bars', [3, -2, 4], { solid: true })],
  ['bars that come back', chart('bars', [3, -6, 4], { solid: true }), chart('bars', [3, 5, 4], { solid: true })],
  ['a tiny loss', chart('bars', [90, 60], { solid: true }), chart('bars', [90, -1], { solid: true })],
  ['bars of several series', chart('bars', [[3, 6], [4, 2]], series), chart('bars', [[3, -4], [4, 2]], series)],
  ['a line', chart('line', [3, 6, 4]), chart('line', [3, -2, 4])],
  ['a line that turns', chart('line', [3, 6, 4]), chart('line', [3, 1, 4])],
]) {
  test(`nothing jumps while ${name} cross${name.startsWith('a ') ? 'es' : ''} a side`, () => {
    let last = picture(from, to, 0)
    for (let step = 1; step <= 800; step++) {
      const next = picture(from, to, step / 400)
      next.blocks.forEach(({ y, height }, i) => {
        near(y, last.blocks[i].y, most, `block ${i} at ${step / 400}`)
        near(y + height, last.blocks[i].y + last.blocks[i].height, most, `end of block ${i} at ${step / 400}`)
      })
      next.amounts.forEach(({ y, alpha }, i) => {
        near(alpha, last.amounts[i].alpha, fastest, `light of amount ${i} at ${step / 400}`)
        if (alpha > fastest) near(y, last.amounts[i].y, most, `amount ${i} at ${step / 400}`)
      })
      last = next
    }
  })
}

/** While an amount rises, it touches a bar that is still as thin as this. */
const thin = 24

test('an amount never hides behind its bar', () => {
  const [gain, loss] = [[3, 6, 4], [3, -5, 4]].map(list => chart('bars', list, { solid: true }))
  for (const [from, to] of [[gain, loss], [loss, gain], [undefined, loss]]) {
    for (let time = .5; time < 2.5; time += .02) {
      const { amounts, blocks } = picture(from, to, time)
      blocks.forEach(({ y, height }, i) => {
        const { y: base, size, alpha } = amounts[i]
        assert.ok(alpha < .02 || height < thin || base <= y || base - size * .75 >= y + height, `${i} at ${time}: ${base} ${y} ${height}`)
      })
    }
  }
})
