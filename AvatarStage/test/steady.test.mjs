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

test('new values on the way continue from what is visible', () => {
  const steps = [[3, 6, 4], [3, -5, 4], [2, 5, -4], [-3, -1, 6]]
  for (const [kind, lists, more] of [['bars', steps], ['line', steps], ['bars', steps.map(list => list.map(value => [value, -value])), { series: ['Nord', 'Süd'] }]]) {
    for (let early = .1; early < 1.4; early += .1) {
      const now = moment(), cards = lists.map(list => chart(kind, list, more)), set = (card, at) => now.set({ values: values(card), count: 3 }, at)
      const seen = (card, at) => { const { context, written } = surface(); face(context, card, now.at(at), 'en'); return written.filter(({ text }) => /^-?[\d.,]+$/.test(text)) }
      set(cards[0], -30)
      cards.slice(1).forEach((card, k) => {
        const before = k && seen(cards[k], k * early)
        set(card, k * early)
        if (before) seen(card, k * early).forEach(({ y, alpha }, i) => {
          near(alpha, before[i].alpha, fastest, `${kind}, light of amount ${i} at ${k} times ${early}`)
          if (alpha > fastest) near(y, before[i].y, most, `${kind}, amount ${i} at ${k} times ${early}`)
        })
      })
    }
  }
})

test('the amount of a valley stays above the names while a line enters', () => {
  const card = chart('line', [90, 40, 70, 30, 80])
  for (let time = .4; time < 2.5; time += .01) {
    const now = moment(), { context, written } = surface()
    now.set({ values: values(card), count: 5 }, 0)
    face(context, card, now.at(time), 'en')
    const names = written.filter(({ text }) => text.startsWith('Tag')), amounts = written.filter(({ text }) => /^-?\d+$/.test(text))
    assert.equal(names.length, amounts.length)
    amounts.forEach(({ text, y, alpha }, i) => assert.ok(alpha < .02 || y < names[i].y - names[i].size * .75, `${text} at ${time}: ${y} ${names[i].y}`))
  }
})

test('the parts of a ring glide when its sum changes', () => {
  const [small, large] = [[30, 20, 10], [130, 20, 10]].map(list => chart('ring', list))
  for (const [from, to] of [[small, large], [large, small]]) {
    const now = moment(), set = (card, at) => now.set({ values: values(card), count: 3 }, at)
    const seen = (card, time) => {
      const ends = [], { context } = surface()
      context.arc = (x, y, radius, start, end) => ends.push(end)
      face(context, card, now.at(time), 'en')
      return ends.slice(0, 3)
    }
    set(from, -30)
    let last = seen(from, 0)
    set(to, 0)
    for (let time = 0; time < 2; time += 1 / 200) {
      const next = seen(to, time)
      next.forEach((end, i) => near(end, last[i], .06, `part ${i} at ${time}`))
      last = next
    }
    near(last[2], 1.5 * Math.PI, .1, 'the whole ring')
  }
})

test('the names of the series glide when their amounts need more room', () => {
  const names = ['Nord', 'Süd', 'West'], cards = [[1, 2, 3], [48000, 3, 9.5], [7, 12000, 8]].map(list => chart('bars', [list, list], { series: names, unit: 'Mio. €' }))
  for (const pause of [.5, 2]) {
    const now = moment(), set = (card, at) => now.set({ values: values(card), count: 2, focus: 1 }, at)
    const seen = (card, time) => {
      const { context, written } = surface()
      face(context, card, now.at(time), 'en')
      return names.map(name => written.find(({ text }) => text === name))
    }
    set(cards[0], -30)
    const first = seen(cards[0], 0)
    let last = first
    cards.slice(1).forEach((card, k) => {
      set(card, k * pause)
      for (let time = k * pause; time < (k + 1) * pause; time += 1 / 200) {
        const next = seen(card, time)
        next.forEach(({ x, size }, i) => {
          near(x, last[i].x, 6, `${names[i]} at ${time}`)
          near(size, last[i].size, 1, `size of ${names[i]} at ${time}`)
        })
        last = next
      }
    })
    assert.ok(last[2].x - first[2].x > 30, 'the last name has moved')
  }
})

/** From the left edge of the next colour to its name. */
const colour = 48

test('an amount in the legend never touches the next colour while it counts', () => {
  const names = ['Nord', 'Süd'], [small, large] = [[3, 2], [4800, 2]].map(list => chart('line', [list, list], { series: names }))
  for (const [from, to] of [[small, large], [large, small]]) {
    const now = moment(), set = (card, at) => now.set({ values: values(card), count: 2, focus: 1 }, at)
    set(from, -30)
    set(to, 0)
    for (let time = 0; time < 2; time += .02) {
      const { context, written } = surface()
      face(context, to, now.at(time), 'en')
      const amount = written[written.findIndex(({ text }) => text === 'Nord') + 1], next = written.find(({ text }) => text === 'Süd')
      assert.ok(amount.x + amount.text.length * amount.size / 2 < next.x - colour, `${amount.text} at ${time.toFixed(2)}`)
    }
  }
})
