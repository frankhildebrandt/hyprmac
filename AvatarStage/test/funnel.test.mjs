import assert from 'node:assert/strict'
import { test } from 'node:test'
import { entries, face, origins, values } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { surface } from './surface.mjs'

const content = (list, more) => ({ title: 'Vom Besuch zum Kauf', chart: { kind: 'funnel', values: list.map((value, i) => ({ label: 'Stufe ' + (i + 1), value })), ...more } })
const shop = content([1000, 400, 100])

/** The bars are the only shapes with round corners. */
function drawn(card, { time = 30, focus, before, locale = 'en' } = {}) {
  const now = moment(), { context, written } = surface(), bars = []
  const set = (next, at) => now.set({ values: values(next), origins: origins(next), count: next.chart.values.length, focus }, at)
  if (before) set(before, -30)
  set(card, 0)
  context.roundRect = (x, y, width, height) => bars.push({ x, y, width, height })
  face(context, card, now.at(time), locale)
  return { bars, written, words: written.map(({ text }) => text) }
}

test('every step is a bar as wide as its value, one below the other around the same middle', () => {
  const { bars } = drawn(shop), middle = ({ x, width }) => x + width / 2
  assert.deepEqual(bars.map(({ width }) => Math.round(1000 * width / bars[0].width)), [1000, 400, 100])
  assert.ok(bars.every(bar => Math.abs(middle(bar) - middle(bars[0])) < .01))
  assert.ok(bars[1].y > bars[0].y + bars[0].height && bars[2].y > bars[1].y + bars[1].height)
})

test('between two steps stands which share goes on', () => {
  const { bars, written } = drawn(shop), share = written.find(({ text }) => text === '40 %')
  assert.ok(share.y > bars[0].y + bars[0].height && share.y < bars[1].y)
  assert.ok(written.some(({ text }) => text === '25 %') && written.filter(({ text }) => text.endsWith('%')).length === 2)
  assert.ok(drawn(content([10000, 30, 0, 0])).words.includes('0.3 %'))
  assert.equal(drawn(content([0, 0])).words.filter(text => text.endsWith('%')).length, 0)
})

test('amounts have their unit and everything stays inside of the card without covering each other', () => {
  const long = content([128000, 64000, 32000, 16000, 8000, 4000, 2000, 1], { unit: 'Bestellungen' })
  long.chart.values[3].label = 'Hat den Warenkorb wirklich geöffnet'
  const { bars, written } = drawn(long)
  assert.ok(written.some(({ text }) => text === '128,000') && written.filter(({ text }) => text === 'Bestellungen').length === 1)
  assert.ok(drawn(content([1000, 400], { unit: '€' })).words.includes('1,000 €'))
  for (const { x, width, height } of bars) assert.ok(x > 130 && x + width < 1790 && width >= 4 && height > 20)
  const areas = written.slice(1).map(({ text, x, y, size, align }) => {
    const width = text.length * size / 2, left = x - width * { left: 0, center: .5, right: 1 }[align]
    assert.ok(left >= 129 && left + width <= 1791 && y < 1000 && size >= 20, text)
    return { left, right: left + width, top: y - size * .75, bottom: y }
  })
  for (const [i, a] of areas.entries()) for (const b of areas.slice(i + 1)) {
    assert.ok(a.right <= b.left || b.right <= a.left || a.bottom <= b.top || b.bottom <= a.top)
  }
})

test('widths, amounts and shares glide to new values', () => {
  const next = content([1000, 800, 100]), at = time => drawn(next, { time, before: shop }).bars[1].width
  assert.ok(at(.1) < at(.6) && at(.6) < at(2))
  const words = drawn(next, { time: .6, before: shop }).words
  assert.ok(!words.includes('40 %') && !words.includes('80 %'), words.join())
})

test('the amounts are right from the first picture on, only the bars grow', () => {
  const { bars, words } = drawn(shop, { time: .8 })
  assert.ok(bars[0].width < drawn(shop).bars[0].width && words.includes('1,000'), words.join())
})

test('the figure points at a whole step', () => {
  const [first, second] = entries(surface().context, shop)
  assert.ok(first.width > .8 && second.y > first.y && first.x - first.width / 2 >= 0 && first.x + first.width / 2 <= 1)
})

/** All pictures of the way to new values, a 200th of a second apart. */
const way = (before, next, more) => Array.from({ length: 320 }, (_, step) => drawn(content(next, more), { time: step / 200, before: content(before, more) }))
const shares = ({ written }) => written.filter(({ text, alpha }) => text.endsWith('%') && alpha > .02).map(({ text }) => parseFloat(text.replace(/[^\d.]/g, '')))

test('shares stay sensible and bars shrink while steps fall to nothing', () => {
  for (const [before, next] of [[[1000, 400, 100], [0, 0, 0]], [[1000, 400, 100], [0, 400, 100]], [[0, 0, 0], [1000, 400, 100]]]) {
    const pictures = way(before, next)
    for (const picture of pictures) for (const share of shares(picture)) assert.ok(share <= 100, `${before} ${next}: ${share}`)
    assert.ok(shares(pictures.at(-1)).length === (next[0] ? 2 : 1 - Number(!next[1])))
  }
  const last = way([1000, 400, 100], [0, 0, 0]).map(({ bars }) => bars[2]?.width ?? 0)
  assert.ok(Math.max(...last) <= last[0] * 1.15, `${last[0]} ${Math.max(...last)}`)
})

test('bars glide when the amounts get more or fewer digits, and never cover them', () => {
  for (const [before, next] of [[[950, 400, 100], [1050, 420, 110]], [[1000000, 400000, 100000], [900, 300, 100]], [[900, 300, 100], [1000000, 400000, 100000]]]) {
    const pictures = way(before, next)
    /** For a moment another bar may be the widest one. */
    const edge = ({ bars }) => Math.max(...bars.map(({ x, width }) => x + width))
    pictures.forEach((picture, i) => {
      const { bars: [{ x, width }], written } = picture, former = edge(pictures[Math.max(0, i - 1)])
      assert.ok(Math.abs(edge(picture) - former) < 20, `${before} ${i}: ${former} ${edge(picture)}`)
      const amount = written.find(({ align }) => align === 'right')
      assert.ok(amount.x - amount.text.length * amount.size / 2 > x + width - 20, `${before} ${i}: ${amount.text}`)
    })
  }
})

test('a tiny share does not look like nothing, and a loss does not look like none', () => {
  assert.ok(drawn(content([100000, 40])).words.includes('< 0.1 %'))
  assert.ok(drawn(content([1000, 996])).words.includes('99.6 %'))
})

test('a long funnel stays readable below a long heading', () => {
  const card = { ...content([128, 64, 32, 16, 8, 4, 2, 1]), label: 'Vertrieb', title: 'Von der ersten Anzeige bis zur Empfehlung an andere Menschen', text: 'Am meisten geht gleich am Anfang verloren.' }
  const { written } = drawn(card), names = written.filter(({ text }) => text.startsWith('Stufe'))
  assert.ok(names.length === 8 && names.every(({ size }) => size >= 20), String(names[0].size))
})

test('new values on the way continue from the visible funnel', () => {
  const lists = [[1000, 400, 100], [20, 900, 5], [80000, 300, 0], [0, 0, 0], [50, 40, 30]]
  for (let early = .1; early < 1.4; early += .1) {
    const now = moment(), cards = lists.map(list => content(list))
    const seen = (card, at) => {
      const { context, written } = surface(), bars = []
      context.roundRect = (x, y, width) => bars.push(width)
      face(context, card, now.at(at), 'en')
      return { bars, shares: written.filter(({ text, alpha }) => text.endsWith('%') && alpha > .02).map(({ text, alpha }) => [parseFloat(text.replace(/[^\d.]/g, '')), alpha]) }
    }
    now.set({ values: values(cards[0]), count: 3 }, -30)
    cards.slice(1).forEach((card, k) => {
      const before = k && seen(cards[k], k * early)
      now.set({ values: values(card), count: 3 }, k * early)
      const after = seen(card, k * early)
      if (!before) return
      after.bars.forEach((width, i) => assert.ok(Math.abs(width - before.bars[i]) < 2, `bar ${i} at ${k} times ${early}: ${before.bars[i]} ${width}`))
      after.shares.forEach(([share, alpha], i) => assert.ok(Math.abs(share - before.shares[i][0]) < 1.1 && Math.abs(alpha - before.shares[i][1]) < .03, `share ${i} at ${k} times ${early}: ${before.shares[i]} ${share} ${alpha}`))
    })
  }
})
