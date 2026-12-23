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
    async use(source, time) {
      shown.set({ source, side: 'right', zoom: 1 })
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
