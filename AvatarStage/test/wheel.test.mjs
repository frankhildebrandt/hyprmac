import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { test } from 'node:test'
import { Box3, Color, Raycaster, Vector3 } from 'three'
import { callClock } from '../src/addon/calls.mjs'
import { loader } from '../src/addon/loader.mjs'
import { surface } from './surface.mjs'

const source = new URL('../../Examples/avatar-addons/lucky-wheel/main.js', import.meta.url)
const { functions } = JSON.parse(readFileSync(new URL('addon.json', source)))
const numbers = functions.fill.parameters.entries.default

/** Load the real prop with a recording canvas in place of the WebKit surface. */
async function wheel() {
  const { context, written, colours } = surface()
  let item
  globalThis.document = { createElement: () => ({ getContext: () => context }) }
  try { item = await loader().create(source.href) } finally { delete globalThis.document }
  function show(entries = numbers, field = 1, since = Infinity, previous = 1, turns = 5, on = false) {
    item.update({
      fill: { values: { entries } },
      spin: { values: { field, turns }, previous: { field: previous }, since },
      light: { values: { on }, previous: { on: false }, since: Infinity },
    })
    item.root.updateMatrixWorld(true)
  }
  return { root: item.root, update: item.update, show, written, colours }
}

test('the first picture shows fields 1 to 8 from the manifest', async () => {
  const { show, written } = await wheel()
  show()
  assert.deepEqual(written.map(word => word.text), ['1', '2', '3', '4', '5', '6', '7', '8'])
})

test('consecutive slides each play one spin, a reset and a still play none', async () => {
  const { root, update, written } = await wheel()
  let clock = callClock()
  function frame(time, serial, entries, field) {
    const calls = {
      fill: { serial, values: { entries } },
      spin: { serial, values: { field, turns: 5 }, previous: { field: 1 } },
      light: { serial: 0, values: { on: false }, previous: { on: false } },
    }
    clock.set(calls, time)
    update(clock.at(calls, time))
    root.updateMatrixWorld(true)
    return root.getObjectByName('Wheel').rotation.z
  }
  frame(0, 0, numbers, 1)
  for (const [time, serial, entries] of [[0, 1, 'A\nB'], [4, 2, 'C\nD']]) {
    assert.equal(frame(time, serial, entries, 2), 0)
    assert.equal(pointed(root, written), entries[0])
    const moving = frame(time + 1, serial, entries, 2)
    const end = frame(time + 4, serial, entries, 2)
    assert.ok(0 < moving && moving < end)
    assert.equal(pointed(root, written), entries.at(-1))
  }
  const reset = frame(8, 0, 'E\nF', 1)
  assert.equal(frame(9, 0, 'E\nF', 1), reset)
  assert.equal(pointed(root, written), 'E')
  clock = callClock()
  frame(10, 2, 'C\nD', 2)
  assert.equal(pointed(root, written), 'D')
})

function visible(root, name) {
  const found = []
  root.traverseVisible(item => { if (item.name === name) found.push(item) })
  return found
}

/** Match the texture under the pointer to what the canvas actually printed there. */
function pointed(root, written) {
  const pointer = root.getObjectByName('Pointer'), wheel = root.getObjectByName('Wheel')
  const sight = new Raycaster(new Vector3(pointer.position.x, wheel.position.y + .33, 1), new Vector3(0, 0, -1))
  const [ink] = sight.intersectObjects(visible(root, 'Text'))
  const [face] = sight.intersectObjects(visible(root, 'Wedge'))
  assert.equal(ink.object.parent, face.object.parent)
  const center = ink.object.getWorldPosition(new Vector3())
  assert.ok(Math.abs(center.x - pointer.position.x) < 1e-8)
  const row = (1 - ink.uv.y) * ink.object.material.map.image.height
  return written.findLast(word => Math.abs(word.y - row) < .01)?.text
}

test('every one of the 77 targets on wheels with 2 to 12 fields lands under the pointer', async () => {
  const { root, show, written } = await wheel()
  for (let count = 2; count <= 12; count++) {
    const texts = Array.from({ length: count }, (_, i) => String.fromCharCode(65 + i))
    for (let field = 1; field <= count; field++) {
      show(texts.join('\n'), field, 4, count, 3)
      assert.equal(visible(root, 'Wedge').length, count)
      assert.equal(visible(root, 'Text').length, count)
      assert.equal(pointed(root, written), texts[field - 1], 'field ' + field + ' of ' + count)
    }
  }
})

test('adjacent colours differ, including where the last field meets the first', async () => {
  const { root, show } = await wheel()
  for (let count = 2; count <= 12; count++) {
    show(Array(count).fill('⭐').join('\n'))
    const colors = visible(root, 'Wedge').map(part => part.material.color.getHexString())
    for (let i = 0; i < count; i++) assert.notEqual(colors.at(i - 1), colors[i], count + ' fields')
  }
})

test('every label contrasts with its field even when the room lights are off', async () => {
  const { root, show, colours } = await wheel()
  const luminance = ({ r, g, b }) => .2126 * r + .7152 * g + .0722 * b
  for (const count of [5, 12]) {
    colours.length = 0
    show(Array(count).fill('Pizza').join('\n'))
    assert.equal(colours.length, count)
    visible(root, 'Wedge').forEach(({ material }, i) => {
      assert.ok(material.isMeshBasicMaterial && !material.toneMapped)
      const field = luminance(material.color), ink = luminance(new Color(colours[i]))
      const ratio = (Math.max(ink, field) + .05) / (Math.min(ink, field) + .05)
      assert.ok(ratio >= 4.5, 'contrast ' + ratio + ' for field ' + (i + 1))
    })
  }
})

test('long entries shrink to fit and single digits stay large', async () => {
  const { root, show, written } = await wheel()
  show('1\nWassermelone\n🍕')
  const width = visible(root, 'Text')[0].material.map.image.width
  const [one, melon, pizza] = written
  assert.equal(melon.text, 'Wassermelone')
  assert.equal(pizza.text, '🍕')
  assert.ok(melon.size < one.size)
  assert.ok(melon.text.length * melon.size / 2 < width)
  assert.ok(one.size >= width / 3)
})

test('all labels stay upright and inside their own wedges in motion and at rest', async () => {
  const { root, show } = await wheel()
  for (const count of [2, 5, 8, 12]) {
    for (const time of [0, .8, 3, 4, Infinity]) {
      show(Array(count).fill('Food').join('\n'), count, time)
      const sectors = visible(root, 'Wedge')
      for (const label of visible(root, 'Text')) {
        const right = new Vector3(1, 0, 0).transformDirection(label.matrixWorld)
        assert.ok(right.x > .99999, 'upright at ' + time)
        const corners = label.geometry.attributes.position
        for (let i = 0; i < corners.count; i++) {
          const point = label.localToWorld(new Vector3().fromBufferAttribute(corners, i))
          const [hit] = new Raycaster(point, new Vector3(0, 0, -1)).intersectObjects(sectors)
          assert.equal(hit?.object.parent.name, label.parent.name, count + ' fields')
        }
      }
    }
  }
})

test('changing the selection only moves the wheel and a refill replaces all lettering once', async () => {
  const { root, show, written } = await wheel()
  const meals = 'Pizza\nSushi\nBurger\nSalat\nPasta'
  show(meals)
  const texture = visible(root, 'Text')[0].material.map
  for (const time of [0, 2, 4, Infinity, 2, 4]) show(meals, 3, time)
  assert.equal(pointed(root, written), 'Burger')
  assert.equal(written.length, 5)
  show('🥗\n🥦')
  assert.equal(pointed(root, written), '🥗')
  assert.equal(visible(root, 'Text')[0].material.map, texture)
  assert.deepEqual(written.map(word => word.text), [...meals.split('\n'), '🥗', '🥦'])
})

test('the pointer tip reaches past the rim and lamps without hiding the winning text', async () => {
  const { root, show, written } = await wheel()
  show('Pizza\nSushi\nBurger\nSalat\nPasta', 3, 4, 1, 0, true)
  const [pointer] = visible(root, 'Pointer')
  const tip = new Box3().setFromObject(pointer).min.y
  const [winner] = visible(root, 'Text').sort((a, b) =>
    b.getWorldPosition(new Vector3()).y - a.getWorldPosition(new Vector3()).y)
  assert.ok(tip > new Box3().setFromObject(winner).max.y)
  const lamps = visible(root, 'Lamp')
  assert.ok(tip < Math.max(...lamps.map(bulb => new Box3().setFromObject(bulb).min.y)))
  assert.ok(lamps.every(bulb => bulb.material.emissiveIntensity > 0))
  assert.equal(pointed(root, written), 'Burger')
})
