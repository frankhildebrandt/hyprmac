import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Scene, Vector3 } from 'three'
import { display } from '../src/display/display.mjs'

const mark = { x: 0, z: 0 }
const shapes = { flat: { width: 1600, height: 900 }, square: { width: 900, height: 900 } }
const load = async source => ({ image: shapes[source], dispose() {} })

/** The width of the room that the camera keeps for the display. */
function screen() {
  const shown = display(new Scene(), assert.fail, load)
  return {
    shown,
    async use(source, time, side = 'right') {
      shown.set(source && { source, side, zoom: 1 })
      await shown.settled()
      shown.draw(time, mark, 1.6, 1.5)
    },
    width(time) {
      shown.draw(time, mark, 1.6, 1.5)
      return shown.space.getSize(new Vector3()).x
    },
  }
}

test('the camera has the full room as soon as the display opens', async () => {
  const shown = screen()
  await shown.use('flat', 0)
  assert.equal(shown.width(0), shown.width(5))
})

test('the room follows the glass when the next slide has another shape', async () => {
  const shown = screen()
  await shown.use('flat', 0)
  const flat = shown.width(5)
  await shown.use('square', 5)
  const start = shown.width(5), middle = shown.width(5.4), end = shown.width(8)
  assert.equal(start, flat)
  assert.ok(middle < start && middle > end)
})

test('the camera stays until most of a closing display has dissolved', async () => {
  const { use, width, shown } = screen()
  await use('flat', 0)
  const open = width(5)
  await use(undefined, 5)
  assert.equal(width(5.3), open)
  assert.equal(shown.side, 'right')
  assert.equal(width(5.9), 0)
})

test('a display that changes sides keeps its room until it opens over there', async () => {
  const { use, width, shown } = screen()
  await use('flat', 0)
  const open = width(5)
  await use('flat', 5, 'left')
  assert.equal(width(6.05), open)
  assert.equal(shown.side, 'right')
  assert.equal(width(6.2), open)
  assert.equal(shown.side, 'left')
})

test('new values reach the same card, another card replaces it', async () => {
  const cards = []
  const createCard = () => {
    const texture = { image: { width: 1920, height: 1080 } }, seen = []
    cards.push(seen)
    return { texture, set: next => seen.push(next.card.value), draw() {}, dispose: () => seen.push('gone'), area: () => ({ x: .2, y: .5 }) }
  }
  const shown = display(new Scene(), assert.fail, load, createCard)
  const show = (source, value, time) => {
    shown.set({ source, card: { value }, side: 'right', zoom: 1, focus: 1 })
    shown.draw(time, mark, 1.6, 1.5)
  }
  show('sales', 1, 0)
  show('sales', 2, 5)
  assert.deepEqual(cards, [[1, 2]])
  assert.ok(shown.attention.strength === 1 || shown.attention.goal.x > 0)
  show('team', 3, 6)
  assert.equal(cards.length, 2)
  shown.draw(20, mark, 1.6, 1.5)
  assert.equal(cards[0].at(-1), 'gone')
})
