import assert from 'node:assert/strict'
import { test } from 'node:test'
import { card } from '../src/cards/card.mjs'
import { entries, face, values } from '../src/cards/face.mjs'
import { moment } from '../src/cards/moment.mjs'
import { surface } from './surface.mjs'

const shop = {
  title: 'So kommt eine Bestellung an',
  flow: {
    nodes: [
      { id: 'shop', text: 'Shop', note: 'Next.js', shape: 'round' }, { id: 'api', text: 'API' }, { id: 'ok', text: 'Bezahlt?', shape: 'decision' },
      { id: 'db', text: 'Bestellungen', shape: 'store', rating: 'bad' }, { id: 'mail', text: 'E-Mail' },
    ],
    links: [{ from: 'shop', to: 'api', text: 'HTTPS' }, { from: 'api', to: 'ok' }, { from: 'ok', to: 'db', text: 'ja' }, { from: 'ok', to: 'mail', text: 'nein' }, { from: 'mail', to: 'shop' }],
  },
}
const chain = count => ({ flow: {
  nodes: Array.from({ length: count }, (_, i) => ({ id: 'n' + i, text: 'Schritt ' + i })),
  links: Array.from({ length: count - 1 }, (_, i) => ({ from: 'n' + i, to: 'n' + (i + 1) })),
} })
const withLinks = (content, change) => ({ ...content, flow: { ...content.flow, links: content.flow.links.map(link => ({ ...link, ...change })) } })

function shown(content, { time = 30, count = content.flow.nodes.length } = {}) {
  const now = moment(), { context, written } = surface()
  now.set({ values: values(content), count: content.flow.nodes.length, shown: count }, 0)
  face(context, content, now.at(time), 'de')
  return written.map(({ text }) => text)
}

test('a flow shows the texts of its boxes and links', () => {
  const words = shown(shop)
  for (const text of ['Shop', 'Next.js', 'API', 'Bezahlt?', 'Bestellungen', 'E-Mail', 'HTTPS', 'ja', 'nein']) assert.ok(words.includes(text), text)
})

test('a link appears together with the later one of its boxes', () => {
  assert.ok(!shown(shop, { count: 3 }).includes('ja'))
  assert.ok(shown(shop, { count: 4 }).includes('ja'))
})

test('every box has a place of its own on the card, also beside a picture', () => {
  const picture = { picture: '/slides/a.png', image: { width: 900, height: 1200 } }
  for (const content of [shop, chain(1), chain(5), chain(12), { ...shop, ...picture }]) {
    const areas = entries(surface().context, content)
    assert.equal(areas.length, content.flow.nodes.length)
    areas.forEach((a, i) => {
      assert.ok(a.x - a.width / 2 >= 0 && a.x + a.width / 2 <= 1 && a.y - a.height / 2 >= 0 && a.y + a.height / 2 <= 1, JSON.stringify(a))
      for (const b of areas.slice(i + 1)) {
        assert.ok(Math.abs(a.x - b.x) >= (a.width + b.width) / 2 - 1e-6 || Math.abs(a.y - b.y) >= (a.height + b.height) / 2 - 1e-6, JSON.stringify([a, b]))
      }
    })
  }
})

test('light runs along active links, so only their card stays alive', () => {
  const paintedIn = content => {
    const { context } = surface()
    let painted = 0
    const live = card(() => ({ ...context.canvas, getContext: () => context }), () => { painted++ })
    live.set({ card: content }, 0)
    live.draw(20)
    painted = 0
    for (let i = 1; i <= 60; i++) live.draw(20 + i / 60)
    return painted
  }
  assert.equal(paintedIn(shop), 0)
  assert.ok(paintedIn(withLinks(shop, { active: true })) >= 28)
})

test('ratings and active links glide to their new state', () => {
  const better = { ...shop, flow: { ...shop.flow, nodes: shop.flow.nodes.map(node => ({ ...node, rating: 'good' })) } }
  assert.equal(values(shop).length, values(better).length)
  assert.notDeepEqual(values(shop), values(better))
  assert.notDeepEqual(values(shop), values(withLinks(shop, { active: true })))
})

test('a long chain folds into lines instead of shrinking its words', () => {
  const areas = entries(surface().context, chain(8)), widths = areas.map(({ width }) => width * 1920)
  assert.ok(new Set(areas.map(({ y }) => y.toFixed(3))).size > 1 && Math.min(...widths) > 280, widths.join())
  const near = (a, b) => Math.abs(a.x - b.x) < 1e-6 || Math.abs(a.y - b.y) < 1e-6
  areas.slice(1).forEach((area, i) => assert.ok(near(area, areas[i]), 'step ' + i))
})
