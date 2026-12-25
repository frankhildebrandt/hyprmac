import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Scene, Vector3 } from 'three'
import { display } from '../src/display/display.mjs'

const mark = { x: 0, z: 0 }
const shapes = { flat: { width: 1600, height: 900 }, square: { width: 900, height: 900 } }
const load = async source => ({ image: shapes[source], dispose() {} })

/** A display whose slides have loaded before it is drawn. */
function screen() {
  const scene = new Scene(), shown = display(scene, assert.fail, load)
  return {
    shown,
    get isVisible() { return scene.getObjectByName('Display').visible },
    async use(source, time, side = 'right') {
      shown.set(source && { source, side, zoom: 1 })
      await shown.settled()
      shown.draw(time, mark, { height: 1.5 }, { aspect: 1.6 })
    },
    /** The width of the room that the camera keeps for the display. */
    width(time) {
      shown.draw(time, mark, { height: 1.5 }, { aspect: 1.6 })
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

test('a display above the figure leaves a framing that would only show its edge', async () => {
  const set = screen()
  const at = (time, more) => {
    set.shown.draw(time, mark, { height: 1.5 }, { aspect: .5625, isCropped: true, ...more })
    return [set.isVisible, set.shown.attention.facing > 0]
  }
  await set.use('flat', 0)
  assert.deepEqual(at(5, { isCropped: false }), [true, true])
  assert.deepEqual(at(5.2), [true, true])
  assert.deepEqual(at(7), [false, false])
  assert.deepEqual(at(7, { aspect: 1.6 }), [false, false])
  assert.deepEqual(at(9, { aspect: 1.6 }), [true, true])
})

test('a display that opens in a cropped picture never appears', async () => {
  const { use, shown } = screen()
  await use(undefined, 0)
  shown.set({ source: 'flat', side: 'right', zoom: 1 })
  await shown.settled()
  for (const time of [1, 1.3, 3]) {
    shown.draw(time, mark, { height: 1.5 }, { aspect: .5625, isCropped: true })
    assert.equal(shown.attention.facing, 0)
  }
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
    shown.draw(time, mark, { height: 1.5 }, { aspect: 1.6 })
  }
  show('sales', 1, 0)
  show('sales', 2, 5)
  assert.deepEqual(cards, [[1, 2]])
  assert.equal(shown.attention.strength, 1)
  show('team', 3, 6)
  assert.equal(cards.length, 2)
  shown.draw(20, mark, { height: 1.5 }, { aspect: 1.6 })
  assert.equal(cards[0].at(-1), 'gone')
})
