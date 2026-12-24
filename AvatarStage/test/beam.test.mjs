import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Box3, BoxGeometry, Group, Mesh, Texture, Vector3 } from 'three'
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
  const place = holder({ create: adding.create, parent: light.body, light, report: assert.fail })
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

test('an item that leaves while it arrives closes from where it is', () => {
  const light = beam(new Group(), .4), bounds = new Box3(new Vector3(-1, 0, -1), new Vector3(1, 2, 1))
  const at = time => {
    light.draw(time, bounds)
    return { width: light.body.scale.x, seen: light.body.visible }
  }
  light.arrive(1)
  assert.equal(at(1.2).seen, false)
  light.leave(1.21)
  assert.equal(at(1.21).seen, false)
  light.arrive(2)
  const { width } = at(2.7)
  light.leave(2.7)
  assert.ok(Math.abs(at(2.7).width - width) < 1e-9 && at(2.8).width < width)
})

const lamp = source => ({ id: 'lamp', addon: 'lamp', source, x: 0, y: 0, z: 0, yaw: 0, scale: 1, calls: {} })

/** Props whose items take memory of the graphics card. freed names the source of everything that has been given back. */
function furnished(ready = Promise.resolve(), report = assert.fail) {
  const freed = [], scene = new Group()
  const made = source => {
    const item = box(), { geometry, material } = item.children[0]
    material.map = new Texture()
    for (const part of [geometry, material, material.map]) part.addEventListener('dispose', () => freed.push(source))
    return { root: item }
  }
  const { create, settled } = loader(source => ready.then(() => ({ default: () => made(source) })))
  return { freed, settled, scene, set: props(scene, { create, report }) }
}

test('an item frees the memory of the graphics card when it is gone', async () => {
  const { freed, settled, set } = furnished()
  const use = async (list, time) => {
    set.set(list, time)
    await settled()
    for (const later of [0, .5, 1, 2]) set.draw(time + later)
  }
  await use([lamp('one')], 0)
  assert.deepEqual(freed, [])
  await use([lamp('two')], 10)
  assert.deepEqual(freed, ['one', 'one', 'one'])
  await use([], 20)
  assert.deepEqual(freed.slice(3), ['two', 'two', 'two'])
})

test('a prop that is taken away while it loads frees its memory as soon as it arrives', async () => {
  for (const isDrawn of [true, false]) {
    const { promise, resolve } = Promise.withResolvers(), { freed, settled, scene, set } = furnished(promise)
    if (isDrawn) set.draw(0)
    set.set([lamp('one')], 1)
    set.set([], 2)
    if (isDrawn) set.draw(2)
    resolve()
    await settled()
    set.draw(3)
    assert.deepEqual([freed, scene.children.length], [['one', 'one', 'one'], 0], `drawn: ${isDrawn}`)
  }
})

test('a prop that is taken away before anybody has seen it frees its memory', async () => {
  const { freed, settled, set } = furnished()
  set.draw(0)
  set.set([lamp('one')], 1)
  await settled()
  set.set([], 2)
  set.draw(2)
  assert.deepEqual(freed, ['one', 'one', 'one'])
})

test('a prop that is already gone reports no error', async () => {
  const problems = [], { promise, reject } = Promise.withResolvers(), { settled, set } = furnished(promise, source => problems.push(source))
  set.set([lamp('one')], 1)
  set.set([], 2)
  set.draw(2)
  reject(new Error('gone'))
  await settled()
  assert.deepEqual(problems, [])
})
