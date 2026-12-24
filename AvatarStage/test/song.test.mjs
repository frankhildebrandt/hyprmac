import assert from 'node:assert/strict'
import { test } from 'node:test'
import { entries, face, origins, values } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { ratings } from '../src/cards/style.mjs'
import { neededBy } from '../src/display/content.mjs'
import { loadTexture, uploading } from '../src/texture.mjs'
import { surface } from './surface.mjs'

const image = { seconds: 200, levels: Array.from({ length: 240 }, (_, i) => i < 24 ? .2 : 1) }
const names = ['Intro', 'Strophe', 'Drop'], parts = [{ text: 'Intro', from: 0 }, { text: 'Strophe', from: 20 }, { text: 'Drop', from: 100 }]
const content = song => ({ title: 'Verlauf', image, song: { file: '/slides/a.wave', sections: parts, ...song } })

function drawn(card, { time = 30, focus, before } = {}) {
  const now = moment(), { context, written, colours } = surface(), blocks = [], lines = []
  const set = (next, at) => now.set({ values: values(next), origins: origins(next), count: next.song.sections.length, focus }, at)
  if (before) set(before, -30)
  set(card, 0)
  context.rect = (x, y, width, height) => blocks.push({ x, y, width, height })
  context.fillRect = (x, y, width, height) => lines.push({ x, y, width, height })
  face(context, card, now.at(time), 'de')
  return { written, blocks, lines, colours, words: written.map(({ text }) => text), find: text => written.find(entry => entry.text === text) }
}

test('the wave is as high as the song is loud and fills the width', () => {
  const { blocks } = drawn(content())
  assert.equal(blocks.length, 240)
  assert.ok(Math.abs(blocks[0].height / blocks[100].height - .2) < .02)
  assert.ok(blocks[0].x >= 130 && blocks.at(-1).x + blocks.at(-1).width <= 1790 && blocks.at(-1).x > 1770)
})

test('sections stand where they begin, with their time', () => {
  const { find, words } = drawn(content()), [a, b, c] = entries(surface().context, content())
  for (const text of [...names, '0:00', '0:20', '1:40', '3:20']) assert.ok(words.includes(text), `${text}: ${words}`)
  assert.ok(Math.abs(find('Drop').x - (130 + 1660 / 2)) < 30)
  assert.ok(Math.abs(a.width / c.width - .2) < .02 && a.x < b.x && b.x < c.x)
})

test('the playhead glides and says its time', () => {
  const at = time => drawn(content({ at: 150 }), { time, before: content({ at: 50 }) }), head = ({ lines }) => lines.find(({ width, height }) => width === 5 && height > 200).x
  assert.ok(head(at(0)) < head(at(.6)) && head(at(.6)) < head(at(5)))
  assert.ok(at(5).words.includes('2:30') && at(0).words.includes('0:50'))
  assert.ok(!drawn(content()).lines.some(({ width, height }) => width === 5 && height > 200))
})

test('a chosen section stands out, and a rating colours its wave', () => {
  const { find } = drawn(content(), { focus: 3 })
  assert.ok(find('Intro').alpha < find('Drop').alpha)
  assert.ok(drawn(content({ sections: [{ ...parts[0], rating: 'bad' }] })).colours.includes(ratings.bad))
})

test('many short sections keep their names apart', () => {
  const sections = Array.from({ length: 16 }, (_, i) => ({ text: `Zwischenteil ${i}`, from: i * 12 })), { written, lines } = drawn(content({ sections }))
  const texts = written.filter(({ text }) => /Zw/.test(text)).map(({ text, x, y, size }) => ({ x, y, size, right: x + text.length * size / 2 }))
  assert.equal(texts.length, 16)
  for (const one of texts) {
    assert.ok(one.size >= 20 && one.x >= 129 && one.right <= 1791, JSON.stringify(one))
    assert.ok(!texts.some(other => other !== one && Math.abs(other.y - one.y) < one.size && other.x < one.right && one.x < other.right))
  }
  const names = written.filter(({ text }) => /Zw/.test(text))
  for (const { x, y, width, height } of lines.filter(({ width }) => width === 3)) {
    assert.ok(!names.some(name => name.x < x && x < name.x + name.text.length * name.size / 2 && y < name.y && name.y - name.size * .7 < y + height), `a line at ${x} crosses a name`)
  }
  const times = written.filter(({ text }) => /^\d+:\d\d$/.test(text)).sort((a, b) => a.x - b.x)
  times.forEach(({ x, text, size, align }, i) => assert.ok(!i || times[i - 1].x + (times[i - 1].text.length + 1) * size / 2 <= (align === 'right' ? x - text.length * size / 2 : x) + 1))
})

test('the page loads the wave of a song like a picture', async () => {
  assert.equal(neededBy(content()), '/slides/a.wave')
  const fetched = globalThis.fetch
  globalThis.fetch = async url => ({ ok: url === '/slides/a.wave', json: async () => image })
  try {
    const uploaded = [], load = uploading({ initTexture: texture => uploaded.push(texture) }, loadTexture)
    const loaded = await load('/slides/a.wave')
    assert.deepEqual(loaded.image, image)
    loaded.dispose()
    assert.equal(uploaded.length, 0)
    await assert.rejects(load('/slides/b.wave'))
  } finally { globalThis.fetch = fetched }
})
