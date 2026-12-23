import assert from 'node:assert/strict'
import { test } from 'node:test'
import { BoxGeometry, Group, Mesh } from 'three'
import { beam } from '../src/addon/beam.mjs'
import { holder } from '../src/addon/holder.mjs'
import { loader } from '../src/addon/loader.mjs'
import { props } from '../src/addon/props.mjs'

const box = () => new Group().add(new Mesh(new BoxGeometry(1, 2, 1).translate(0, 1, 0)))
const heard = []
const items = { a: { root: box() }, b: { root: box(), update: ({ calls }) => heard.push(calls) }, lamp: { root: box() } }
const load = () => loader(source => Promise.resolve({ default: () => items[source] }))

/** A holder with a beam that shows a at the start. */
async function staged() {
  const parent = new Group(), light = beam(parent), adding = load()
  const place = holder({ create: adding.create, parent: light.body, beam: light, report: assert.fail })
  const use = async (source, time) => {
    place.set({ addon: source, source, calls: { [source]: { serial: 0, values: {} } } }, time)
    await adding.settled()
  }
  await use('a', 0)
  const at = time => {
    place.advance(time)
    place.update({ calls: place.calls(time) }, time)
    return { item: place.item, width: light.body.scale.x, glow: light.column.visible }
  }
  return { use, at, again: place.again }
}

test('the first item stands on the stage at once', async () => {
  const { at } = await staged()
  assert.deepEqual(at(5), { item: items.a, width: 1, glow: false })
})

test('the next item comes out of the light in which the last one leaves', async () => {
  const { use, at } = await staged()
  at(9.9)
  await use('b', 10)
  assert.equal(at(10).item, items.a)
  const leaving = at(10.2)
  assert.ok(leaving.item === items.a && leaving.width < .9 && leaving.glow)
  const narrow = at(10.35)
  assert.ok(narrow.item === items.b && narrow.width < .02)
  assert.ok(at(10.6).width > .1 && at(10.6).width < 1)
  assert.deepEqual(at(12), { item: items.b, width: 1, glow: false })
  assert.ok(heard.every(calls => 'b' in calls))
})

test('a prop opens out of the light and closes again before it is gone', async () => {
  const scene = new Group(), adding = load(), set = props(scene, { create: adding.create, report: assert.fail })
  const lamp = { id: 'lamp', addon: 'lamp', source: 'lamp', x: 1, y: 0, z: 0, yaw: 0, scale: 1, calls: {} }
  set.draw(0)
  set.set([lamp], 1)
  await adding.settled()
  set.draw(1.1)
  set.draw(1.55)
  const [group] = scene.children, width = () => group.children[0].scale.x
  assert.ok(width() < .02)
  assert.equal(set.boxes()[0].box.max.x, 1.5)
  set.draw(3)
  assert.equal(width(), 1)
  set.set([], 4)
  assert.deepEqual(set.boxes(), [])
  set.draw(4)
  set.draw(4.2)
  assert.ok(width() < .9 && scene.children.length === 1)
  set.draw(5)
  assert.equal(scene.children.length, 0)
})

test('a skipped moment does not delay the next item', async () => {
  const { use, at } = await staged()
  at(9)
  await use('b', 10)
  at(10)
  assert.equal(at(11).width, 1)
})

test('an item can go and come back as it was', async () => {
  const { again, at } = await staged()
  at(9)
  again()
  at(10)
  assert.ok(at(10.2).width < .9)
  assert.deepEqual(at(12), { item: items.a, width: 1, glow: false })
})
