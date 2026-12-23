import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Box3, BoxGeometry, Group, Mesh, MeshBasicMaterial, Vector3 } from 'three'
import { curtain } from '../src/addon/curtain.mjs'
import { holder } from '../src/addon/holder.mjs'
import { loader } from '../src/addon/loader.mjs'
import { castOnFloor, castsOnFloor } from '../src/room/shadow.mjs'

const hall = () => new Group().add(new Mesh(new BoxGeometry(12, 3, 4).translate(0, 1.5, 0), new MeshBasicMaterial()))
const rooms = { hall: { root: hall() }, gallery: { root: hall() } }

/** Which room is there and whether its left and right sides are visible. */
async function staged() {
  const parent = new Group(), light = curtain(parent)
  const adding = loader(source => Promise.resolve({ default: () => rooms[source] }))
  const place = holder({ create: adding.create, parent: light.body, light, report: assert.fail })
  const use = async (source, time) => {
    place.set({ addon: source ?? 'construct', source }, time)
    await adding.settled()
  }
  const at = time => {
    place.advance(time)
    const { item } = place
    const planes = item?.root.children[0].material.clippingPlanes ?? []
    const sees = x => Boolean(item) && planes.every(plane => plane.distanceToPoint(new Vector3(x, 1, 0)) >= 0)
    return { item, left: sees(-3), right: sees(3), glow: light.sheet.visible }
  }
  return { use, at }
}

test('the first room is there at once', async () => {
  const { use, at } = await staged()
  await use('hall', 0)
  assert.deepEqual(at(0), { item: rooms.hall, left: true, right: true, glow: false })
})

test('a room builds up from the left behind a curtain of light', async () => {
  const { use, at } = await staged()
  await use(undefined, 0)
  at(9)
  await use('hall', 10)
  at(10)
  const half = at(10.8)
  assert.deepEqual(half, { item: rooms.hall, left: true, right: false, glow: true })
  assert.deepEqual(at(13), { item: rooms.hall, left: true, right: true, glow: false })
})

test('the last room gives way to the holodeck before the next one comes', async () => {
  const { use, at } = await staged()
  await use('hall', 0)
  at(9)
  await use('gallery', 10)
  at(10)
  assert.deepEqual(at(10.5), { item: rooms.hall, left: false, right: true, glow: true })
  assert.deepEqual(at(11.1), { item: rooms.gallery, left: false, right: false, glow: true })
  assert.deepEqual(at(14), { item: rooms.gallery, left: true, right: true, glow: false })
})

test('the empty holodeck remains when no room follows', async () => {
  const { use, at } = await staged()
  await use('hall', 0)
  at(9)
  await use(undefined, 10)
  at(10)
  assert.equal(at(12).item, undefined)
  assert.equal(at(14).glow, false)
})

test('furniture casts its soft shadow only while it is there', () => {
  const light = curtain(new Group()), plinth = new Mesh(new BoxGeometry(1, 1, 1), new MeshBasicMaterial())
  plinth.castShadow = true
  plinth.position.x = 3
  light.body.add(plinth)
  castOnFloor(light.body)
  const bounds = new Box3(new Vector3(-6, 0, -2), new Vector3(6, 3, 2)), casts = time => {
    light.draw(time, bounds)
    return castsOnFloor(plinth)
  }
  light.arrive(10)
  assert.deepEqual([10, 10.8, 13].map(casts), [false, false, true])
  light.leave(20)
  assert.deepEqual([20, 20.4, 20.89].map(casts), [true, true, false])
})

test('a room that leaves while it builds up goes back the way it came', () => {
  const light = curtain(new Group()), wall = new Mesh(new BoxGeometry(12, 3, 4), new MeshBasicMaterial())
  light.body.add(wall)
  const bounds = new Box3(new Vector3(-6, 0, -2), new Vector3(6, 3, 2)), sees = (x, time) => {
    light.draw(time, bounds)
    return wall.material.clippingPlanes[0].distanceToPoint(new Vector3(x, 0, 0)) >= 0
  }
  light.arrive(10)
  assert.deepEqual([-3, 3].map(x => sees(x, 10.75)), [true, false])
  light.leave(10.75)
  assert.deepEqual([-3, 3].map(x => sees(x, 10.75)), [true, false])
  assert.equal(sees(-3, 11.19), false)
  assert.ok(light.isClosed(11.3))
})
