import assert from 'node:assert/strict'
import { test } from 'node:test'
import { BoxGeometry, Fog, Group, Mesh, MeshBasicMaterial, Scene } from 'three'
import { holder } from '../src/addon/holder.mjs'
import { loader } from '../src/addon/loader.mjs'
import { venue } from '../src/addon/venue.mjs'
import { backdrop, falling, rising } from '../src/room/backdrop.mjs'

const hall = () => new Group().add(new Mesh(new BoxGeometry(12, 3, 4).translate(0, 1.5, 0), new MeshBasicMaterial()))
const rooms = { hall: { root: hall() }, gallery: { root: hall() } }

/** Which room is there, whether it stands there itself, and what the wall shows. */
function staged() {
  const scene = new Scene(), wall = backdrop(scene), place = venue(scene, wall)
  const adding = loader(source => Promise.resolve({ default: () => rooms[source] }))
  const items = holder({ create: adding.create, parent: place.body, light: place, report: assert.fail })
  const use = async source => {
    items.set({ addon: source ?? 'construct', source }, 0)
    await adding.settled()
  }
  const at = time => {
    wall.set({ backdrop: 'holodeck', duration: 0 }, time, undefined, items.isLeaving && !place.isLeaving ? place.body : undefined)
    items.advance(time)
    wall.tick(time, 1)
    const { fall, progress } = wall.uniforms
    return { item: items.item, stands: place.body.visible, falls: fall.value >= 0, rises: fall.value < 0 && progress.value < 1 }
  }
  return { scene, use, at }
}

test('the first room is there at once', async () => {
  const { use, at } = staged()
  await use('hall')
  assert.deepEqual(at(0), { item: rooms.hall, stands: true, falls: false, rises: false })
})

test('a room builds up as a picture on the wall and then stands there itself', async () => {
  const { use, at } = staged()
  at(9)
  await use('hall')
  at(10)
  assert.deepEqual(at(10 + rising / 2), { item: rooms.hall, stands: false, falls: false, rises: true })
  assert.deepEqual(at(10 + rising), { item: rooms.hall, stands: true, falls: false, rises: false })
})

test('the last room falls as a picture, and the next one comes when everything lies on the floor', async () => {
  const { use, at } = staged()
  await use('hall')
  at(9)
  await use('gallery')
  assert.deepEqual(at(10), { item: rooms.hall, stands: false, falls: true, rises: false })
  assert.equal(at(10 + falling - .1).falls, true)
  assert.deepEqual(at(10 + falling + .1), { item: rooms.gallery, stands: false, falls: false, rises: true })
  assert.deepEqual(at(14), { item: rooms.gallery, stands: true, falls: false, rises: false })
})

test('the empty holodeck remains when no room follows', async () => {
  const { use, at } = staged()
  await use('hall')
  at(9)
  await use(undefined)
  at(10)
  assert.deepEqual(at(10 + falling), { item: undefined, stands: true, falls: false, rises: false })
})

test('a room that is still building up falls as well', async () => {
  const { use, at } = staged()
  at(9)
  await use('hall')
  at(10)
  at(10.5)
  await use(undefined)
  assert.deepEqual(at(10.6), { item: rooms.hall, stands: false, falls: true, rises: false })
  assert.equal(at(13).item, undefined)
})

test('the fog that a room gives to its parent covers the stage only while the room stands there', async () => {
  const { scene, use, at } = staged(), fog = new Fog(0x223344, 1, 9)
  const { root } = rooms.gallery, enter = () => { root.parent.fog = fog }
  root.addEventListener('added', enter)
  at(9)
  await use('gallery')
  at(10)
  assert.equal(scene.fog, null)
  at(10 + rising)
  assert.equal(scene.fog, fog)
  await use('hall')
  at(20)
  assert.equal(scene.fog, null)
  root.removeEventListener('added', enter)
})

test('the walking limits belong to the room on view through loading, failure and the wall transition', async () => {
  const scene = new Scene(), wall = backdrop(scene), place = venue(scene, wall)
  const gallery = { minZ: -1 }, hallSpace = { minZ: -4 }
  const pending = Promise.withResolvers(), errors = []
  const create = async source => {
    if (source === 'hall') return pending.promise
    if (source === 'broken') throw new Error('missing room')
    return { root: hall() }
  }
  const items = holder({ create, parent: place.body, light: place, report: source => errors.push(source) })
  const use = (source, space) => items.set({ addon: source ?? 'construct', source, space }, 0)
  const limits = time => {
    if (!items.isLoading) wall.set({ backdrop: 'holodeck' }, time, undefined, items.isLeaving && !place.isLeaving ? place.body : undefined)
    items.advance(time)
    return items.space
  }
  await use('gallery', gallery)
  assert.deepEqual(limits(0), gallery)
  await use('broken', hallSpace)
  assert.deepEqual(errors, ['broken'])
  assert.deepEqual(limits(1), gallery)
  const loading = use('hall', hallSpace)
  assert.deepEqual(limits(2), gallery)
  pending.resolve({ root: hall() })
  await loading
  assert.deepEqual(limits(3), gallery)
  assert.deepEqual(limits(3 + falling), hallSpace)
  await use(undefined)
  assert.deepEqual(limits(7), hallSpace)
  assert.equal(limits(7 + falling), undefined)
})
