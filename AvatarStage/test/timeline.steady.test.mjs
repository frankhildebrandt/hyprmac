import assert from 'node:assert/strict'
import { test } from 'node:test'
import { face, origins, values } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { surface } from './surface.mjs'

/** Two pictures that follow each other are this many seconds apart. */
const step = 1 / 200
/** Nothing that is visible moves or fades faster than this between two of them. */
const farthest = 40, fastest = .12

const plan = (today, ...entries) => ({ title: 'Plan', timeline: { today, entries: entries.map(([text, from, to, note]) => ({ text, from, to, note })) } })

/** The words of every picture while one card after the other arrives. The first one has settled before. */
function pictures(cards, pause) {
  const now = moment(), list = []
  const set = (card, time) => now.set({ values: values(card), origins: origins(card), count: card.timeline.entries.length }, time)
  set(cards[0], -30)
  cards.forEach((card, k) => {
    const start = Math.max(0, k - 1) * pause, end = k === cards.length - 1 ? start + 2 : start + pause
    if (k) set(card, start)
    for (let time = start; k && time < end; time += step) {
      const { context, written } = surface()
      face(context, card, now.at(time), 'en')
      list.push({ time, written })
    }
  })
  return list
}

/** The words that have to be steady. A date that is counted on may change its text. */
function assertSteady(list, isMeant) {
  const seen = entry => entry.alpha > fastest
  list.slice(1).forEach(({ time, written }, i) => {
    const last = list[i].written.filter(isMeant), next = written.filter(isMeant)
    for (const [a, b] of [[last, next], [next, last]]) for (const word of a.filter(seen)) {
      const same = b.filter(({ text }) => text === word.text).some(({ x, y, alpha }) => Math.hypot(x - word.x, y - word.y) < farthest && Math.abs(alpha - word.alpha) < fastest)
      assert.ok(same, `${word.text} at ${time.toFixed(3)}: ${JSON.stringify([word, b.filter(({ text }) => text === word.text)])}`)
    }
  })
}
const named = (...names) => ({ text }) => names.includes(text)

test('events stay calm when new dates arrive while they change places', () => {
  const beta = date => plan(undefined, ['Alpha', '2026-01'], ['Beta', date], ['Gamma', '2026-06'])
  for (let pause = .4; pause < .9; pause += .04) assertSteady(pictures(['2026-04', '2026-09', '2026-03', '2026-12'].map(beta), pause), named('Alpha', 'Beta', 'Gamma'))
})

test('events that begin or end on the same day change places calmly, too', () => {
  const [apart, same] = ['2026-02', '2026-06'].map(date => plan(undefined, ['Alpha', '2026-06'], ['Beta', date], ['Gamma', '2026-09']))
  for (const cards of [[apart, same], [same, apart]]) assertSteady(pictures(cards, 1), named('Alpha', 'Beta', 'Gamma'))
})

/** Outside of a glow the opacity of the context counts, inside of it only that of a colour. */
test('an event that is out of sight leaves no ring', () => {
  const beta = date => plan(undefined, ['Alpha', '2026-01'], ['Beta', date], ['Gamma', '2026-06']), now = moment()
  const { context } = surface(), fills = []
  const recorder = new Proxy(context, {
    get: (target, name) => name === 'fill' ? () => target.shadowBlur && target.globalAlpha && fills.push(target.fillStyle) : target[name],
    set: (target, name, value) => { target[name] = value; return true },
  })
  for (const [date, time] of [['2026-04', -30], ['2026-09', 0]]) now.set({ values: values(beta(date)), origins: origins(beta(date)), count: 3 }, time)
  face(recorder, beta('2026-09'), now.at(.6), 'en')
  const isSolid = colour => /^#/.test(colour)
  assert.equal(fills.filter(isSolid).length, 2, JSON.stringify(fills))
})

test('today glides along the line, also past the first and the last event', () => {
  const today = date => plan(date, ['Alpha', '2026-02-01'], ['Beta', '2026-06-01'])
  for (const pause of [.5, 2]) assertSteady(pictures(['2026-01-01', '2026-04-01', '2026-09-01', '2026-01-15'].map(today), pause), named('today'))
})

test('the dates of a plan leave before new ones come', () => {
  const until = date => plan(undefined, ['Alpha', '2026-01-05', '2026-03-01'], ['Beta', '2026-02-01', date])
  for (const pause of [.5, 2]) assertSteady(pictures(['2026-04-01', '2027-10-01', '2026-03-10'].map(until), pause), ({ text }) => !named('Alpha', 'Beta')({ text }))
})

test('the dates of a plan keep their distance on the way to another scale', () => {
  const until = date => plan(undefined, ['Alpha', '2026-01-05', '2026-03-01'], ['Beta', '2026-02-01', date])
  for (const { time, written } of pictures(['2026-04-01', '2029-10-01', '2026-03-10'].map(until), 2)) {
    const dates = written.filter(({ text, alpha }) => alpha > .4 && /\d|^[A-Z][a-z]{2}$/.test(text)).sort((a, b) => a.x - b.x)
    dates.slice(1).forEach(({ text, x, size }, i) => assert.ok(x - dates[i].x > (text.length + dates[i].text.length) / 2 * size * .47, `${dates[i].text} ${text} at ${time.toFixed(2)}`))
  }
})

test('the note of a bar changes its side calmly', () => {
  const until = date => plan(undefined, ['Alpha', '2026-01', '2026-12'], ['Beta', '2026-07', date, 'twelve weeks'])
  for (const pause of [.5, .7, 2]) assertSteady(pictures(['2026-08', '2026-12', '2026-08'].map(until), pause), named('twelve weeks'))
  const sides = pictures(['2026-08', '2026-12', '2026-08'].map(until), 2).map(({ written }) => written.find(named('twelve weeks'))?.align).filter(Boolean)
  assert.deepEqual(sides.filter((side, i) => side !== sides[i - 1]), ['left', 'right', 'left'])
})
