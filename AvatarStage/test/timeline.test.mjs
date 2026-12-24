import assert from 'node:assert/strict'
import { test } from 'node:test'
import { dayOf, nameOf, ticks } from '../src/cards/dates.mjs'
import { entries, face, origins, values } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { separate } from '../src/cards/separate.mjs'
import { surface } from './surface.mjs'

const plan = { title: 'Der Umzug', timeline: { today: '2026-03-10', entries: [
  { text: 'Planung', from: '2026-01-12', to: '2026-02-13', state: 'done', note: '4 Wochen' },
  { text: 'Umzug der Daten', from: '2026-02', to: '2026-04-15', state: 'active' },
  { text: 'Alles läuft', from: '2026-05-01', state: 'open' },
] } }
const story = { title: 'Wie es begann', timeline: { entries: [
  { text: 'Gründung', from: '2019' }, { text: 'Erster Kunde', from: '2019-06' }, { text: 'Zweites Büro', from: '2023-02-14', note: 'Hamburg' }, { text: 'Heute', from: '2026' },
] } }

function shown(content, time = 30) {
  const now = moment(), { context, written } = surface()
  now.set({ values: values(content), origins: origins(content), count: content.timeline.entries.length }, 0)
  face(context, content, now.at(time), 'de')
  return written
}
const words = (...args) => shown(...args).map(({ text }) => text)

test('a date can be a day, a month or a year', () => {
  assert.deepEqual(['1970-01-02', '1970-02', '1971'].map(date => dayOf(date)), [1, 31, 365])
  assert.deepEqual(['1970-01-02', '1970-02', '1970'].map(date => dayOf(date, true)), [2, 59, 365])
  assert.deepEqual(['2026-03-14', '2026-03', '2026'].map(date => nameOf(date, 'de')), ['14. März 2026', 'März 2026', '2026'])
})

test('a scale has a few round dates, whatever its length', () => {
  for (const days of [3, 10, 40, 100, 300, 900, 3000, 20000]) {
    const list = ticks(20000, 20000 + days, 10, 'de')
    assert.ok(list.length >= 2 && list.length <= 10, `${list.length} for ${days}`)
    assert.ok(list.every(({ day }) => day >= 20000 && day <= 20000 + days) && list.every(({ text }, i) => !i || text !== list[i - 1].text), JSON.stringify(list))
  }
})

test('places stay near their wishes, apart from each other and between the ends', () => {
  const places = separate([{ wish: 9, size: 2 }, { wish: 9.5, size: 2 }, { wish: 10, size: 2 }], 0, 10)
  assert.deepEqual(places, [5, 7, 9])
  assert.deepEqual(separate([{ wish: 1, size: 1 }, { wish: 5, size: 1 }]), [1, 5])
})

test('a plan shows all of its texts, its months and today', () => {
  const text = words(plan)
  for (const word of ['Planung', '4 Wochen', 'Umzug der Daten', 'Alles läuft', 'heute']) assert.ok(text.includes(word), word)
  assert.ok(text.some(word => /^Feb/.test(word)))
})

test('dates without an end become a line of events', () => {
  const text = words(story)
  for (const word of ['Gründung', '2019', 'Juni 2019', 'Zweites Büro', '14. Feb. 2023', 'Hamburg']) assert.ok(text.includes(word), word + text)
})

test('words of an event stand at its date and its frame fits them', () => {
  const event = content => {
    const [area] = entries(surface().context, content), name = shown(content).find(({ text }) => text === 'Start')
    return { middle: area.x * 1920, x: name.x, width: area.width * 1920 }
  }
  const { middle, x, width } = event({ timeline: { entries: [{ text: 'Start', from: '2026-02-01' }, { text: 'Ziel', from: '2026-12-24' }] } })
  assert.ok(Math.abs(middle - x) < 1 && width < 500, JSON.stringify({ middle, x, width }))
  assert.ok(x < 500, 'a short word needs little room at the edge: ' + x)
})

test('today has room above the first row of a plan', () => {
  const written = shown(plan), find = word => written.find(({ text }) => text === word).y
  assert.ok(find('heute') - find('Der Umzug') > 70, JSON.stringify([find('heute'), find('Der Umzug')]))
})

test('every entry has a place of its own on the card', () => {
  const crowded = { timeline: { entries: Array.from({ length: 10 }, (_, i) => ({ text: 'Ereignis Nummer ' + i, from: `2026-01-${10 + i}` })) } }
  for (const content of [plan, story, crowded, { ...plan, picture: '/a.png', image: { width: 900, height: 1200 } }]) {
    const areas = entries(surface().context, content)
    areas.forEach((a, i) => {
      assert.ok(a.x - a.width / 2 >= 0 && a.x + a.width / 2 <= 1 && a.y - a.height / 2 >= 0 && a.y + a.height / 2 <= 1, JSON.stringify(a))
      for (const b of areas.slice(i + 1)) {
        assert.ok(Math.abs(a.x - b.x) >= (a.width + b.width) / 2 - 1e-6 || Math.abs(a.y - b.y) >= (a.height + b.height) / 2 - 1e-6, JSON.stringify([a, b]))
      }
    })
  }
})

test('a bar appears at its place and glides to a new date', () => {
  const now = moment(), first = values(plan)
  now.set({ values: first, origins: origins(plan), count: 3 }, 0)
  assert.equal(now.at(.1).value(0), first[0])
  now.set({ values: first.map(value => value + 10), count: 3 }, 20)
  assert.equal(now.at(20).value(0), first[0])
  assert.equal(now.at(30).value(0), first[0] + 10)
})

const at = entries => ({ timeline: { entries } })
/** What a card draws at some seconds after it has changed. The places are those of roundRect, lineTo and fillText. */
function changing(first, second, seconds) {
  const now = moment(), set = (content, time) => now.set({ values: values(content), origins: origins(content), count: content.timeline.entries.length }, time)
  set(first, 0)
  set(second, 20)
  return seconds.map(time => {
    const { context, written } = surface(), bars = [], tips = []
    const recorder = new Proxy(context, {
      get: (target, name) => name === 'roundRect' ? (x, y, width) => bars.push({ x, width }) : name === 'lineTo' ? x => tips.push(x) : target[name],
      set: (target, name, value) => { target[name] = value; return true },
    })
    face(recorder, second, now.at(20 + time), 'de')
    return { bars, tips, written }
  })
}
const steps = Array.from({ length: 40 }, (_, i) => i / 20)

test('bars and milestones stay on the card while their dates change', () => {
  const plans = [
    [at([{ text: 'Konzept', from: '2026-01', to: '2026-03' }]), at([{ text: 'Konzept', from: '2026-01', to: '2027-12' }])],
    [at([{ text: 'Start', from: '2026-03' }, { text: 'Bau', from: '2026-01', to: '2026-03' }]), at([{ text: 'Start', from: '2025-01' }, { text: 'Bau', from: '2026-01', to: '2026-03' }])],
  ]
  for (const [first, second] of plans) for (const { bars, tips } of changing(first, second, steps)) {
    for (const { x, width } of bars) assert.ok(x > 100 && x + width < 1820, `${x} ${width}`)
    for (const x of tips) assert.ok(x > 80 && x < 1840, 'tip ' + x)
  }
})

test('two events that change places are out of sight in that moment', () => {
  const events = date => at([{ text: 'Alpha', from: '2026-01' }, { text: 'Beta', from: date }, { text: 'Gamma', from: '2026-06' }])
  let last
  for (const { written } of changing(events('2026-04'), events('2026-09'), Array.from({ length: 120 }, (_, i) => i / 60))) {
    const beta = written.find(({ text }) => text === 'Beta')
    if (beta && last && Math.hypot(beta.x - last.x, beta.y - last.y) > 60) assert.ok(Math.min(beta.alpha, last.alpha) < .3, JSON.stringify([last, beta]))
    if (beta) last = beta
  }
  assert.equal(last.alpha, 1)
})

test('today stands at an event of today', () => {
  const words = shown({ timeline: { today: '2026-12-23', entries: [{ text: 'Start', from: '2026-01-05' }, { text: 'Ziel', from: '2026-12-23' }] } })
  const [today, goal] = ['heute', 'Ziel'].map(word => words.find(({ text }) => text === word))
  assert.ok(Math.abs(today.x - goal.x) < 5, `${today.x} ${goal.x}`)
})

test('the note of a growing bar stays on its side', () => {
  const content = at([{ text: 'A', from: '2026-01', to: '2026-02' }, { text: 'Betrieb', from: '2026-03', to: '2026-12', note: 'zwölf Wochen' }])
  const sides = steps.map(time => shown(content, .5 + time).find(({ text }) => text === 'zwölf Wochen')?.align).filter(Boolean)
  assert.equal(new Set(sides).size, 1)
})

test('a note without room beside its bar stands inside of it', () => {
  const plans = [['2026-01', '2026-12'], ['2026-02', '2026-12'], ['2026-01', '2026-02'], ['2026-11', '2026-12']].map(([from, to]) =>
    at([{ text: 'Planung', from: '2026-01', to: '2026-12' }, { text: 'Ausbau', from, to, note: 'mit drei Firmen' }]))
  const found = plans.map(content => {
    const [{ bars, written }] = changing(content, content, [10]), { x, align } = written.find(({ text }) => text === 'mit drei Firmen'), bar = bars.at(-1), wide = 15 * 16
    const left = align === 'right' ? x - wide : x
    return left >= bar.x + bar.width ? 'after' : left + wide <= bar.x ? 'before' : left >= bar.x && left + wide <= bar.x + bar.width ? 'inside' : 'across'
  })
  assert.deepEqual(found, ['inside', 'inside', 'after', 'before'])
})

test('a scale also has steps for a thousand years, and blank names do no harm', () => {
  assert.ok(ticks(dayOf('1100'), dayOf('2026'), 6, 'de').length >= 3)
  assert.ok(shown(at([{ text: ' ', from: '2026', to: '2027' }])).every(({ x, y }) => Number.isFinite(x + y)))
})

test('names of crowded timelines keep their distance', () => {
  const long = 'Einführung der neuen Umgebung', caption = 'Ein Satz unter dem Zeitstrahl'
  for (const title of ['Kurz', 'Ein sehr langer Titel, der ganz sicher zwei Zeilen auf dieser Karte braucht']) for (let count = 2; count <= 10; count++) for (const to of [undefined, '2027-01']) {
    const content = { title, lead: 'Eine Einleitung', text: caption, ...at(Array.from({ length: count }, (_, i) => ({ text: long, from: '2026-0' + (i % 9 + 1), to, note: 'Hamburg' }))) }
    const written = shown(content), foot = written.find(({ text }) => text === caption)
    const names = written.filter(({ text }) => long.includes(text) || text === 'Hamburg' || /^\w+\.? 2026$/.test(text))
    assert.ok(Math.max(...names.map(({ y }) => y)) < foot.y - foot.size * .8, `${title.length} ${count} ${to}`)
  }
})
