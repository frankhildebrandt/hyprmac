import assert from 'node:assert/strict'
import { test } from 'node:test'
import { BoxGeometry, Group, Mesh } from 'three'
import { loader } from '../src/addon/loader.mjs'
import { holder } from '../src/addon/holder.mjs'
import { ease } from '../src/addon/ease.mjs'
import { props } from '../src/addon/props.mjs'

/** Modules by source. A deferred one resolves when the test calls open. */
const library = modules => source => Promise.resolve(modules[source]).then(create => ({ default: create }))
const item = changes => () => ({ root: new Group(), ...changes })
const collect = () => {
  const problems = []
  return { problems, report: (source, error) => problems.push([source, error.message]) }
}

test('an add-on receives Three.js, the shape helpers and file loaders', async () => {
  let kit
  const load = loader(library({ a: given => { kit = given; return { root: new Group() } } }))
  await load.create('a')
  assert.equal(kit.THREE.Mesh, Mesh)
  assert.equal(typeof kit.shape.oval, 'function')
  assert.deepEqual(Object.keys(kit.load), ['model', 'texture', 'json'])
})

test('an add-on without a root is refused with a clear reason', async () => {
  const load = loader(library({ a: () => ({}) }))
  await assert.rejects(load.create('a'), /root/)
})

test('the previous item stays until the next one has loaded', async () => {
  const parent = new Group(), first = new Group(), second = new Group()
  let open
  const waiting = new Promise(done => { open = done })
  const load = loader(library({ a: () => ({ root: first }), b: () => waiting.then(() => ({ root: second })) }))
  const place = holder({ create: load.create, parent, report: assert.fail })
  place.use('a')
  await load.settled()
  place.use('b')
  assert.deepEqual(parent.children, [first])
  open()
  await load.settled()
  assert.deepEqual(parent.children, [second])
})

test('a late item does not replace a newer choice', async () => {
  const parent = new Group(), newer = new Group()
  let open
  const waiting = new Promise(done => { open = done })
  const load = loader(library({ slow: () => waiting.then(item()), quick: () => ({ root: newer }) }))
  const place = holder({ create: load.create, parent, report: assert.fail })
  place.use('slow')
  place.use('quick')
  open()
  await load.settled()
  assert.deepEqual(parent.children, [newer])
})

test('an add-on that fails is reported once and the stage continues', async () => {
  const { problems, report } = collect()
  const load = loader(library({
    broken: () => { throw new Error('no model') },
    later: item({ update() { throw new Error('bad frame') } }),
  }))
  const place = holder({ create: load.create, parent: new Group(), report })
  place.use('broken')
  await load.settled()
  place.use('later')
  await load.settled()
  place.update({}, 1)
  place.update({}, 2)
  assert.deepEqual(problems, [['broken', 'no model'], ['later', 'bad frame']])
})

const lamp = changes => ({ id: 'lamp', source: 'lamp', x: 1, y: 0, z: 2, yaw: 90, scale: 1, calls: {}, ...changes })
const call = (serial, on, before) => ({ switch: { serial, values: { on }, previous: { on: before } } })

/** A stage with one add-on that records every update. */
async function stagedProps() {
  const seen = [], scene = new Group()
  const load = loader(library({ lamp: item({ update: (calls, time) => seen.push([calls.switch, time]) }) }))
  return { seen, scene, load, set: props(scene, { create: load.create, report: assert.fail }) }
}

test('a prop appears at its mark, moves smoothly and leaves the stage', async () => {
  const { scene, load, set } = await stagedProps()
  set.set([lamp()], 0)
  await load.settled()
  set.draw(5)
  const [group] = scene.children
  assert.deepEqual([group.position.x, group.position.z, group.scale.x], [1, 2, 1])
  assert.ok(Math.abs(group.rotation.y - Math.PI / 2) < 1e-9)
  set.set([lamp({ x: 3 })], 10)
  set.draw(10)
  assert.equal(group.position.x, 1)
  set.draw(20)
  assert.equal(group.position.x, 3)
  set.set([], 21)
  assert.equal(scene.children.length, 0)
})

test('a prop sees the last call, the values before it and the time since it', async () => {
  const { seen, load, set } = await stagedProps()
  set.set([lamp({ calls: call(0, false, false) })], 0)
  await load.settled()
  set.draw(1)
  assert.deepEqual(seen.at(-1)[0], { values: { on: false }, previous: { on: false }, since: Infinity })
  set.set([lamp({ calls: call(1, true, false) })], 4)
  set.draw(4.5)
  assert.deepEqual(seen.at(-1)[0], { values: { on: true }, previous: { on: false }, since: .5 })
  set.set([lamp({ x: 2, calls: call(1, true, false) })], 5)
  set.draw(6)
  assert.equal(seen.at(-1)[0].since, 2)
})

test('a call that was already made when the prop appeared does not play again', async () => {
  const { seen, load, set } = await stagedProps()
  set.set([lamp({ calls: call(3, true, false) })], 7)
  await load.settled()
  set.draw(7)
  assert.equal(seen.at(-1)[0].since, Infinity)
})

test('ease runs from the previous value to the new one', () => {
  const at = since => ease({ values: { open: 1 }, previous: { open: 0 }, since }, 'open', 2)
  assert.deepEqual([at(0), at(1), at(2), at(Infinity)], [0, .5, 1, 1])
  assert.equal(ease({ values: { on: true }, previous: { on: false }, since: 9 }, 'on', 1), 1)
})

test('without a source the built-in item returns, or nothing', async () => {
  const load = loader(library({ a: item() }))
  const own = new Group(), parent = new Group(), empty = new Group()
  const figure = holder({ create: load.create, parent, report: assert.fail, initial: { root: own } })
  const room = holder({ create: load.create, parent: empty, report: assert.fail })
  for (const place of [figure, room]) place.use('a')
  await load.settled()
  assert.equal(empty.children.length, 1)
  for (const place of [figure, room]) await place.use(undefined)
  assert.deepEqual([parent.children, empty.children], [[own], []])
})

test('a prop reports the space it takes up at its place and size', async () => {
  const mesh = new Mesh(new BoxGeometry(1, 2, 1).translate(0, 1, 0))
  const load = loader(library({ lamp: () => ({ root: new Group().add(mesh) }) }))
  const set = props(new Group(), { create: load.create, report: assert.fail })
  set.set([lamp({ yaw: 0, scale: 2 })], 0)
  assert.deepEqual(set.boxes(), [])
  await load.settled()
  set.draw(5)
  const [{ id, box }] = set.boxes()
  assert.equal(id, 'lamp')
  assert.deepEqual([box.min.toArray(), box.max.toArray()], [[0, 0, 1], [2, 4, 3]])
})
