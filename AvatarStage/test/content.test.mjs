import assert from 'node:assert/strict'
import { test } from 'node:test'
import { axis } from '../src/cards/axis.mjs'
import { card } from '../src/cards/card.mjs'
import { aside } from '../src/cards/aside.mjs'
import { entries, face, values } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { tokens } from '../src/cards/syntax.mjs'
import { isNumeric } from '../src/cards/table.mjs'
import { fit } from '../src/cards/text.mjs'
import { clock } from '../src/cards/timer.mjs'
import { contents } from '../src/display/content.mjs'
import { surface } from './surface.mjs'

const table = { title: 'Umsatz', table: { columns: ['Team', '2025', '2026'], rows: [['Nord', '4,1', '5,6'], ['Süd', '3,0', '2,9']] } }
const code = { code: 'let name = "Axo" // hello\n\nprint(name)' }

function written(content, now = {}) {
  const { context, written } = surface(), shown = moment()
  shown.set({ values: values(content), count: 9 }, 0)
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

test('text keeps clear of the picture beside it', () => {
  const words = 'Ein Satz, der ohne das Bild über die ganze Breite der Karte laufen würde, weil er lang ist'
  for (const [width, height] of [[1600, 900], [900, 1200], [500, 500]]) {
    const content = { title: words, items: [words, words], picture: '/slides/a.png', image: { width, height } }
    const { left } = aside(content)
    assert.ok(left > 860 && left < 1920)
    for (const { text, x } of written(content)) assert.ok(x + text.length * 20 < left, text)
    for (const { x, width } of entries(surface().context, content)) assert.ok((x + width / 2) * 1920 < left)
  }
  assert.equal(aside({ title: 'x' }), undefined)
})

test('the card with a picture waits until the picture is there', async () => {
  let arrive
  const load = source => new Promise(resolve => { arrive = () => resolve({ source, image: { width: 4, height: 3 }, dispose() {} }) })
  const seen = []
  const createCard = () => ({ texture: {}, set: next => seen.push(next.image), area() {}, draw() {}, dispose() {} })
  const shown = contents(assert.fail, load, createCard)
  shown.set({ source: 'a', card: { title: 'x', picture: '/slides/a.png' } })
  assert.equal(shown.ready(0), undefined)
  arrive()
  await shown.settled()
  assert.ok(shown.ready(1).texture)
  assert.deepEqual(seen, [{ width: 4, height: 3 }])
  shown.set({ source: 'b', card: { qr: 'https://a.b/?c=d&e' } })
  assert.equal(shown.ready(2), undefined)
  arrive()
  await shown.settled()
  assert.ok(shown.ready(3).texture)
})

test('pictures side by side stay whole, large and apart', () => {
  const wide = { width: 1600, height: 900 }, tall = { width: 900, height: 1600 }
  for (const images of [[wide, wide], [tall, tall, tall], [wide, tall, wide], [wide, wide, wide, wide]]) {
    const content = { title: 'New', text: 'It is faster', pictures: images.map((_, i) => ({ file: 'x', label: 'Label ' + i })), images }
    const areas = entries(surface().context, content)
    areas.forEach(({ x, y, width, height }, i) => {
      assert.ok(Math.abs(width * 1920 / (height * 1080) - images[i].width / images[i].height) < 1e-6)
      assert.ok(x - width / 2 >= 0 && x + width / 2 <= 1 && y - height / 2 >= 0 && y + height / 2 <= 1)
      for (const other of areas.slice(0, i)) {
        assert.ok(Math.abs(x - other.x) >= (width + other.width) / 2 || Math.abs(y - other.y) >= (height + other.height) / 2)
      }
    })
    if (images.length === 3) assert.ok(areas.every(({ height }) => Math.abs(height - areas[0].height) < 1e-9))
    assert.ok(areas.reduce((sum, { width, height }) => sum + width * height, 0) > .15, JSON.stringify(areas))
    assert.deepEqual(written(content).filter(({ text }) => text.startsWith('Label')).length, images.length)
  }
})

test('a comparison waits until all of its pictures are there', async () => {
  const waiting = [], freed = [], failed = [], seen = []
  const load = source => new Promise((resolve, reject) => waiting.push(() => source === 'bad' ? reject(new Error('gone')) : resolve({ image: source, dispose: () => freed.push(source) })))
  const createCard = () => ({ texture: {}, set: next => seen.push(next.images), area() {}, draw() {}, dispose() {} })
  const shown = contents((source, error) => failed.push([source, error.message]), load, createCard)
  const show = (source, ...files) => shown.set({ source, card: { pictures: files.map(file => ({ file })) } })
  show('a', '1', '2')
  waiting[0]()
  await Promise.resolve()
  assert.equal(shown.ready(0), undefined)
  waiting[1]()
  await shown.settled()
  assert.ok(shown.ready(1))
  assert.deepEqual(seen, [['1', '2']])
  show('b', '3', 'bad')
  waiting[2](), waiting[3]()
  await shown.settled()
  assert.deepEqual(failed, [['bad', 'gone']])
  assert.deepEqual(freed, ['3'])
})

test('a few entries grow until they fill most of the card', () => {
  const steps = ['a', 'b', 'c'].map(text => ({ text, state: 'open' })), rows = [['a', '1'], ['b', '2'], ['c', '3']]
  for (const content of [{ items: ['a', 'b', 'c'] }, { steps }, { table: { columns: ['x', 'y'], rows } }]) {
    const { y, height } = entries(surface().context, { title: 'Kurz', ...content }).at(-1)
    assert.ok(y + height / 2 > .78, `${Object.keys(content)} end at ${y + height / 2}`)
  }
})

/** The left and right end of a written text, with the letters of the test surface. */
const reach = ({ x, text, align, size }) => {
  const wide = text.length * size / 2, left = align === 'right' ? x - wide : align === 'center' ? x - wide / 2 : x
  return [left, left + wide]
}

test('long amounts and labels stay apart', () => {
  const values = Array.from({ length: 9 }, (_, i) => ({ label: 'x', value: 99999.99 + i }))
  const now = { value: i => values[i].value, range: { low: 0, high: 100_010 } }
  const amounts = written({ chart: { kind: 'bars', values } }, now).filter(({ text }) => /^(99|100)\./.test(text)).map(reach)
  assert.equal(amounts.length, 9)
  for (let i = 1; i < 9; i++) assert.ok(amounts[i - 1][1] < amounts[i][0], `${amounts[i - 1]} | ${amounts[i]}`)

  const tile = { label: 'Eine lange Beschriftung der Kachel', value: 1, trend: 123456789 }
  const [label, trend] = [/^Eine/, /^123/].map(start => reach(written({ tiles: [tile, tile, tile] }, { value: () => 1 }).find(({ text }) => start.test(text))))
  assert.ok(label[1] < trend[0], `${label} | ${trend}`)

  const [heading] = written({ label: 'w'.repeat(20) + ' ' + 'w'.repeat(39), title: 'a', qr: 'x', image: { width: 9, height: 9 } }).map(reach)
  assert.ok(heading[1] < 1240, String(heading))
})

test('a text that loses lines says so and never breaks an emoji', () => {
  const { context } = surface(), limits = { width: 200, lines: 2, size: 20, weight: 500 }
  const { lines } = fit(context, 'eins zwei drei vier fünf sechs sieben acht neun zehn '.repeat(6), limits)
  assert.equal(lines.length, 2)
  assert.ok(lines[1].endsWith('…') && context.measureText(lines[1]).width <= 200)
  for (const width of [200, 210, 220]) {
    assert.ok(fit(context, '😀'.repeat(60), { ...limits, width }).lines[0].isWellFormed())
  }
})

test('bars keep their direction in a low card', () => {
  const chart = { values: [{ value: 8 }, { value: -5 }] }
  for (const height of [90, 200, 700]) {
    const { level, top, bottom } = axis({ chart }, { x: 0, y: 100, width: 800, height }, { low: -5, high: 8 })
    assert.ok(level(8) < level(0) && level(0) < level(-5))
    assert.ok(level(8) >= top && level(-5) <= bottom)
  }
})

/** A line over many days with long names. */
const month = { chart: { kind: 'line', unit: 'Stück', values: Array.from({ length: 30 }, (_, i) => ({ label: `${i + 1}. Nov.`, value: 100 + i })) } }
const focused = (content, focus) => {
  const { context, written } = surface(), now = moment()
  now.set({ values: values(content), count: 30, focus }, 0)
  face(context, content, now.at(30), 'de')
  return written.filter(({ alpha }) => alpha > .05)
}
const settled = (content, focus) => focused(content, focus).map(({ text }) => text)

test('a long line names only as many points as are readable', () => {
  const labels = settled(month).filter(text => text.includes('.'))
  assert.ok(labels.length >= 4 && labels.length < 30 && labels.every(text => /^\d+\. Nov\.$/.test(text)), labels.join('|'))
  assert.ok(settled(month, 14).includes('14. Nov.'))
})

test('the frame around a chosen point holds its amount and its name', () => {
  const frames = entries(surface().context, month)
  for (const chosen of [1, 14, 30]) {
    const { x, width } = frames[chosen - 1], left = (x - width / 2) * 1920, right = left + width * 1920
    for (const text of [`${chosen}. Nov.`, String(99 + chosen)]) {
      const [from, to] = reach(focused(month, chosen).find(entry => entry.text === text))
      assert.ok(left < from && to < right, `${text}: ${left} ${from} ${to} ${right}`)
    }
  }
})

test('a long line shows the amount of its last or its chosen point', () => {
  const amounts = focus => settled(month, focus).filter(text => /^1\d\d$/.test(text))
  assert.deepEqual([amounts(), amounts(14)], [['129'], ['113']])
})

test('a ring shows its sum and the share of a chosen part', () => {
  const ring = unit => ({ chart: { kind: 'ring', unit, values: [30, 50, 20, 100].map(value => ({ label: 'x', value })) } })
  assert.ok(settled(ring('h')).includes('200 h'))
  const chosen = settled(ring('h'), 2)
  assert.ok(chosen.includes('25 %') && !chosen.includes('200 h'))
  assert.ok(!settled(ring('%')).includes('200 %'))
})

test('money shows cents or none, and the unit follows the visible number', () => {
  const shown = value => settled({ number: { value, unit: '€' } })
  assert.deepEqual([shown(48250.5), shown(120)], [['48.250,50', '€'], ['120', '€']])
  const unit = value => written({ number: { value: 12000, unit: 'Anfragen' } }, { value: () => value }).find(({ text }) => text === 'Anfragen').x
  assert.ok(unit(988) < unit(12000))
})

test('a long point beside a QR code keeps its end', () => {
  const items = ['Code mit der Kamera scannen', 'Fehler gleich hier melden, damit wir sie noch vor dem Wochenende beheben können.']
  const texts = written({ title: 'Neue Suche', items: [...items, items[1]], qr: 'x', image: { width: 9, height: 9 } }).map(({ text }) => text)
  assert.ok(texts.every(text => !text.includes('…')), texts.join('|'))
})

test('names and amounts at both ends of a long line stay on the card', () => {
  const values = Array.from({ length: 31 }, (_, i) => ({ label: `Donnerstag, ${i + 1}. Januar`, value: 1234567.89 + i }))
  for (const focus of [1, 31]) for (const beside of [{}, { qr: 'x', image: { width: 9, height: 9 } }]) {
    const content = { chart: { kind: 'line', values }, ...beside }, { context, written: texts } = surface(), now = moment()
    now.set({ values: values.map(({ value }) => value), count: 31, focus }, 0)
    face(context, content, now.at(30), 'de')
    for (const [from, to] of texts.map(reach)) assert.ok(from >= 90 && to <= (beside.qr ? 1170 : 1830), `${from} to ${to}`)
    const names = texts.filter(({ text, alpha }) => /Januar/.test(text) && alpha > .05).map(reach)
    for (let i = 1; i < names.length; i++) assert.ok(names[i - 1][1] < names[i][0], names.join(' | '))
  }
})

test('a number that shrinks never runs into its unit', () => {
  for (const content of [{ number: { value: 5, unit: 'Euro' } }, { tiles: [{ label: 'x', value: 5, unit: 'Euro' }, { label: 'y', value: 5 }] }]) {
    const texts = written(content, { value: () => 1250000 })
    const [amount, unit] = ['1.250.000', 'Euro'].map(wanted => reach(texts.find(({ text }) => text === wanted)))
    assert.ok(amount[1] < unit[0] && unit[1] < 1830, `${amount} | ${unit}`)
  }
})

test('a short unit stands beside every amount, a long one once above them', () => {
  const chart = (kind, unit) => ({ title: 'x', chart: { kind, unit, values: [{ label: 'a', value: 95 }, { label: 'b', value: 60 }] } })
  for (const kind of ['bars', 'line']) {
    assert.deepEqual(settled(chart(kind, 's')).filter(text => / s$|^s$/.test(text)), ['95 s', '60 s'])
    const long = settled(chart(kind, 'Mio. €'))
    assert.ok(long.includes('Mio. €') && long.includes('95'))
  }
})

const twelve = kind => ({ title: 'x', chart: { kind, unit: 'km', values: ['Januar', 'Mai', 'September', 'Oktober'].flatMap(label => [0, 1, 2].map(i => ({ label, value: 1200 + i }))) } })

test('with many columns even a short unit stands once above them', () => {
  const texts = settled(twelve('bars'))
  assert.equal(texts.filter(text => text.includes('km')).length, 1)
})

test('all names below the columns have the same size', () => {
  const sizes = written(twelve('bars')).filter(({ text }) => /^(Jan|Mai|Sep|Okt)/.test(text)).map(({ size }) => size)
  assert.ok(sizes.length > 6 && sizes[0] > 0, sizes.join())
  assert.equal(new Set(sizes).size, 1)
})

test('the title of an opening slide stands out from its short line below', () => {
  const sizeOf = card => written(card).find(({ text }) => text.startsWith('Ein')).size
  const plain = sizeOf({ title: 'Ein Vortrag', text: 'Wort '.repeat(40) }), opening = sizeOf({ title: 'Ein Vortrag', text: 'Aus einer Datei' })
  assert.ok(opening >= 1.3 * plain, `${opening} ${plain}`)
  const longest = written({ label: 'x', title: 'Ein Titel mit sehr vielen Worten '.repeat(4), text: 'Wort '.repeat(24) })
  assert.ok(longest.every(({ y, size }) => y - size > 40 && y < 1040), JSON.stringify(longest))
})

test('the points of all columns have one size, unless a single one is very long', () => {
  const sizes = (...items) => {
    const columns = items.map(texts => ({ title: 'Spalte', items: texts.map(text => ({ text })) }))
    return written({ title: 'Angebote', columns }).filter(({ text }) => !['Angebote', 'Spalte'].includes(text)).map(({ size }) => size)
  }
  assert.equal(new Set(sizes(['1 Nutzer', 'Telefonhilfe'], ['Zehn Nutzer'], ['Beliebig viele'])).size, 1)
  const [short, ...long] = sizes(['kurz'], ['Donaudampfschifffahrtsgesellschaftskapitän'])
  assert.ok(short > 1.2 * long[0], `${short} ${long}`)
})

test('the values of all tiles stand on one line and have one size, unless a single one is very long', () => {
  const values = (...tiles) => written({ title: 'Stand', tiles: tiles.map(([value, unit]) => ({ label: 'Name', value, unit })) })
    .filter(({ text, size }) => /^[\d.,]+$/.test(text) && size > 30)
  const even = values([12840], [82, 'ms'], [7])
  assert.equal(even.length, 3)
  assert.equal(new Set(even.map(({ size }) => size)).size, 1)
  const uneven = values([7], [125e12])
  assert.ok(uneven[0].size > 1.2 * uneven[1].size, JSON.stringify(uneven))
  for (const row of [even, uneven]) assert.ok(row.every(({ y }) => Math.abs(y - row[0].y) < 1e-6), JSON.stringify(row))
})

test('an amount stands below its point where the line comes from above, if there is room', () => {
  const line = amounts => ({ kind: 'line', values: amounts.map((value, i) => ({ label: 'q' + i, value })) }), chart = line([8, 5, 9, 6])
  const shown = amounts => written({ chart }, { value: i => amounts[i] }).filter(({ text }) => /^\d$/.test(text)).map(({ y }) => y)
  const [first, valley, peak, last] = shown([8, 5, 9, 6])
  assert.ok(peak < first && last > first && valley > last, [first, valley, peak, last].join())
  const above = written({ chart: { ...chart, kind: 'bars' } }, { value: i => [8, 5, 9, 6][i] }).filter(({ text }) => /^\d$/.test(text)).map(({ y }) => y)
  assert.ok(valley > above[1] + 40 && last > above[3] + 40 && Math.abs(peak - above[2]) < 1)
  const names = written({ chart: line([8, 0, 9, 6]) }, { value: i => [8, 0, 9, 6][i] })
  assert.ok(names.find(({ text }) => text === '0').y < names.find(({ text }) => text === 'q1').y - 40)
})
