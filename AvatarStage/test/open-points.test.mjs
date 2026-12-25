import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { test } from 'node:test'
import { Vector3 } from 'three'
import { loader } from '../src/addon/loader.mjs'
import { sizeOf } from '../src/addon/size.mjs'
import { surface } from './surface.mjs'

const source = new URL('../addons/open-points/main.mjs', import.meta.url)
const { functions } = JSON.parse(readFileSync(new URL('addon.json', source)))
const empty = functions.show.parameters.entries.default

/** Load the real prop with a recording canvas for each label. */
async function hologram() {
  const surfaces = []
  let item
  globalThis.document = {
    createElement: () => {
      const recorder = surface(), canvas = { getContext: () => recorder.context }
      surfaces.push({ canvas, ...recorder })
      return canvas
    },
  }
  try { item = await loader().create(source.href) } finally { delete globalThis.document }
  const printed = label => surfaces.find(({ canvas }) => canvas === label.material.map.image)

  /** What the audience reads, from top to bottom. */
  function show(entries, before = entries, since = Infinity, time = 0) {
    item.update({ show: { values: { entries }, previous: { entries: before }, since } }, time)
    item.root.updateMatrixWorld(true)
    const labels = []
    item.root.traverseVisible(part => { if (part.name === 'Label') labels.push(part) })
    return labels.map(label => {
      const [number, keyword] = printed(label).written.slice(-2)
      return { label, number: number.text, text: keyword.text, size: keyword.size, colour: printed(label).colours.at(-2),
        y: label.getWorldPosition(new Vector3()).y, opacity: label.material.opacity }
    }).sort((a, b) => b.y - a.y)
  }
  return { root: item.root, show, surfaces }
}

const lines = rows => rows.map(({ number, text }) => number + ' ' + text)

test('every open point floats below the last one with its number and keyword', async () => {
  const { show } = await hologram()
  const rows = show('1 Colour\n2 Room\n5 Date')
  assert.deepEqual(lines(rows), ['1 Colour', '2 Room', '5 Date'])
  assert.ok(rows.every(({ opacity }) => opacity === 1))
  assert.ok(rows[0].y - rows[1].y > .2 && rows[1].y - rows[2].y > .2)
})

test('nothing open leaves only a calm glow', async () => {
  const { root, show } = await hologram()
  assert.deepEqual(show(empty), [])
  const column = root.getObjectByName('Column')
  assert.ok(column.visible && column.material.uniforms.strength.value > 0)
  const low = column.scale.y
  show('1 Colour')
  assert.ok(column.scale.y > 2 * low)
})

test('a decided point turns green, dissolves and makes room for the others', async () => {
  const { show } = await hologram()
  const before = '1 Colour\n2 Room\n3 Date', after = '1 Colour\n2 ✓ Room\n3 Date'
  const [first, open] = show(before)
  const green = show(after, before, .5)
  assert.deepEqual(lines(green), ['1 Colour', '2 ✓ Room', '3 Date'])
  assert.notEqual(green[1].colour, open.colour)
  assert.equal(green[0].colour, first.colour)
  assert.equal(green[1].opacity, 1)
  const fading = show(after, before, 1.7)[1]
  assert.ok(0 < fading.opacity && fading.opacity < 1 && fading.y > green[1].y)
  assert.deepEqual(lines(show(after, before, 3)), ['1 Colour', '3 Date'])
  assert.deepEqual(show(after, before, 3).map(row => row.y), show(after).map(row => row.y))
})

test('a point that is only left out fades without a sign of a decision', async () => {
  const { show } = await hologram()
  const [, room] = show('1 Colour\n2 Room')
  const fading = show('1 Colour', '1 Colour\n2 Room', .2)[1]
  assert.equal(fading.text, 'Room')
  assert.equal(fading.colour, room.colour)
  assert.deepEqual(lines(show('1 Colour', '1 Colour\n2 Room', 3)), ['1 Colour'])
})

test('a reopened point and a new one appear', async () => {
  const { show } = await hologram()
  const before = '1 ✓ Colour', after = '1 Colour\n2 Room'
  assert.deepEqual(show(after, before, 0), [])
  assert.deepEqual(lines(show(after, before, 3)), ['1 Colour', '2 Room'])
})

test('the same moment gives the same picture in any order', async () => {
  const { show } = await hologram()
  const before = '1 Colour\n2 Room', after = '2 ✓ Room\n3 Date'
  const look = since => show(after, before, since, 7).map(({ label, colour, ...row }) => row)
  const first = [.4, 1.8, 2.4].map(look)
  assert.deepEqual([2.4, 1.8, .4].map(look).reverse(), first)
})

test('a corrected keyword changes in place', async () => {
  const { show } = await hologram()
  const [old] = show('1 Color')
  const [row, ...others] = show('1 Colour', '1 Color', .1)
  assert.deepEqual([row.text, row.y, row.opacity, others.length], ['Colour', old.y, 1, 0])
})

test('no open point disappears silently', async () => {
  const { show } = await hologram()
  const many = Array.from({ length: 9 }, (_, i) => `${i + 1} Point`)
  assert.deepEqual(show(many.join('\n')).map(row => row.number), ['1', '2', '3', '4', '5', '+4'])
  assert.deepEqual(lines(show('Colour\n\n 7. Room \n7 Date\n3D print')), ['1 Colour', '7 Room', '7 Date', '4 3D print'])
})

test('long keywords shrink and end in an ellipsis at last', async () => {
  const { show } = await hologram()
  const [short, long, endless] = show(`1 Room\n2 Conference room\n3 ${'Conference '.repeat(5)}`)
  assert.ok(short.size > long.size && long.size >= endless.size)
  assert.equal(long.text, 'Conference room')
  assert.ok(endless.text.endsWith('…'))
})

test('the camera knows the whole size before the first point appears', async () => {
  const { root, show } = await hologram()
  const size = sizeOf(root)
  show(Array.from({ length: 6 }, (_, i) => `${i + 1} Point`).join('\n'))
  const full = sizeOf(root)
  assert.ok(size.every((side, i) => i < 3 ? side <= full[i] + .02 : side >= full[i] - .02), `${size} / ${full}`)
})

test('labels are only drawn again when their text changes', async () => {
  const { show, surfaces } = await hologram()
  const count = () => surfaces.reduce((sum, { written }) => sum + written.length, 0)
  show('1 Colour\n2 Room', '', .5)
  const drawn = count()
  for (const since of [.6, 1, 3]) show('1 Colour\n2 Room', '', since)
  assert.ok(drawn > 0)
  assert.equal(count(), drawn)
})
