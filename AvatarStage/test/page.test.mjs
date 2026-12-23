import assert from 'node:assert/strict'
import { test } from 'node:test'
import { glowing } from '../src/cards/style.mjs'
import { pages } from '../src/film/page.mjs'
import { listen } from '../src/film/words.mjs'
import { surface } from './surface.mjs'

/** A sheet of paper that is twice as dense as a card. */
function studio(files = {}) {
  const { context, pictures } = surface(), loaded = [], freed = []
  Object.assign(context.canvas, { width: 3840, height: 2160, getContext: () => context, toDataURL: type => `data:${type};base64,AAAA` })
  const load = async source => {
    loaded.push(source)
    if (!files[source]) throw new Error('Cannot load ' + source)
    return { image: files[source], dispose: () => freed.push(source) }
  }
  return { page: pages(load, () => context.canvas), pictures, loaded, freed }
}

test('a page shows the whole card with every entry and tells where its words are', async () => {
  const { picture, words } = await studio().page({ source: 'card:1', card: { title: 'Plan', items: ['Eins', 'Zwei', 'Drei'] }, zoom: 2 })
  assert.equal(picture, 'data:image/jpeg;base64,AAAA')
  assert.deepEqual(words.filter(({ text }) => !/^\d$/.test(text)).map(({ text }) => text), ['Plan', 'Eins', 'Zwei', 'Drei'])
  for (const { x, y, width, size } of words) assert.ok(x > 0 && x + width < 1 && size > .01 && y - size > 0 && y < 1)
})

test('the place of a word does not depend on its alignment', async () => {
  const { words } = await studio().page({ source: 'card:1', card: { table: { columns: ['Team', 'Umsatz'], rows: [['Nord', '4,1']] } } })
  const { x, width } = words.find(({ text }) => text === '4,1'), heading = words.find(({ text }) => text === 'Umsatz')
  assert.ok(Math.abs(x + width - heading.x - heading.width) < 1e-9 && x > heading.x)
})

test('a picture fits on the page as a whole', async () => {
  const set = studio({ '/tall.png': { width: 100, height: 200 } })
  const { words } = await set.page({ source: '/tall.png' })
  assert.deepEqual(set.pictures[0].slice(1), [690, 0, 540, 1080])
  assert.deepEqual([words, set.freed], [[], ['/tall.png']])
})

test('a card waits for its own pictures, a missing one is an error', async () => {
  const set = studio({ '/a.png': { width: 10, height: 10 } })
  await set.page({ source: 'card:1', card: { title: 'a', picture: '/a.png' } })
  assert.deepEqual([set.loaded, set.pictures.length], [['/a.png'], 1])
  await assert.rejects(set.page({ source: '/b.png' }), /Cannot load/)
})

test('light around a shape grows with the density of the page', () => {
  const { context } = surface(), blurs = []
  context.scale(2, 2)
  glowing(context, '#fff', 40, () => blurs.push(context.shadowBlur))
  assert.deepEqual(blurs, [80])
})

test('pages in the same design load its files once', async () => {
  const set = studio({ '/a.png': { width: 10, height: 10 }, '/b.png': { width: 10, height: 10 } })
  const inDesign = logo => ({ source: 'card:1', card: { title: 'a' }, design: { colors: ['#e30613'], background: ['#ffffff'], logo } })
  for (const logo of ['/a.png', '/a.png', '/b.png']) await set.page(inDesign(logo))
  assert.deepEqual([set.loaded, set.freed], [['/a.png', '/b.png'], ['/a.png']])
})

test('a page is not printed without the logo of its design', async () => {
  const slide = { source: 'card:1', card: { title: 'a' }, design: { colors: ['#e30613'], background: ['#ffffff'], logo: '/gone.png' } }
  await assert.rejects(studio().page(slide), /gone\.png/)
})

test('a text that is squeezed into its place stays so on a page', () => {
  const widths = [], context = { ...surface().context, font: '40px a', textAlign: 'left', measureText: () => ({ width: 900 }), getTransform: () => ({ a: 1, d: 1, e: 0, f: 0 }), fillText: (...all) => widths.push(all[3]) }
  const words = listen({ context, width: 1000, height: 1000 })
  context.fillText('long', 0, 0, 500)
  assert.deepEqual([widths, words[0].width], [[500], .5])
})
