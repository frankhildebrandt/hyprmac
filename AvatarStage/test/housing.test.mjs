import assert from 'node:assert/strict'
import { test } from 'node:test'
import {
  BoxGeometry, Color, Float32BufferAttribute, Group, Mesh, MeshBasicMaterial, PointLight, ShaderMaterial, Texture,
} from 'three'
import { holder } from '../src/addon/holder.mjs'
import { roomItem } from '../src/addon/room-item.mjs'
import { fixture } from './projector-fixture.mjs'

test('the room owns one description, even when the colour getter fails at the next update', () => {
  const errors = []
  const lamp = new Color()
  let working = true
  const room = roomItem({
    root: new Group(),
    projector: {
      get color() {
        if (!working) throw new Error('lamp failed')
        return lamp
      },
    },
    update() { working = false },
  }, 'hall', (source, error) => errors.push(error.message))
  assert.ok(room.projector)
  room.update({}, 1)
  room.update({}, 2)
  assert.deepEqual(errors, ['Projector: lamp failed'])
  assert.equal(room.projector, undefined)
})

test('the outlet must meet the top of a casing that fits under the glass', () => {
  for (const change of [
    p => { delete p.outlet }, p => { delete p.model },
    p => { p.outlet.y = NaN }, p => { p.outlet.y = .07 },
    p => { p.outlet.x = -.3 }, p => { p.outlet.z = .1 },
    p => { p.model.children[0].position.y = .05; p.outlet.y = .09 },
    p => { p.model.children[0].scale.x = 2 },
    p => { p.model.children[0].scale.y = NaN },
    p => { p.model.children[0].scale.y = 2; p.model.children[0].position.y = .08; p.outlet.y = .16 },
  ]) {
    const item = fixture(), errors = []
    change(item.projector)
    const room = roomItem(item, 'hall', (source, error) => errors.push(error.message))
    assert.equal(errors.length, 1, String(change))
    assert.match(errors[0], /^Projector:/)
    assert.equal(room.projector, undefined)
  }
})

test('a projector cannot borrow objects or resources from the room', () => {
  for (const share of [
    (item, part) => item.root.add(item.projector.model),
    (item, part) => item.root.add(new Mesh(part.geometry, new MeshBasicMaterial())),
    (item, part) => item.root.add(new Mesh(new BoxGeometry(), part.material)),
    item => { item.root = item.projector.model },
  ]) {
    const item = fixture(), errors = []
    const { model } = item.projector, part = model.children[0]
    share(item, part)
    const parent = model.parent
    roomItem(item, 'hall', (source, error) => errors.push(error.message))
    assert.equal(errors.length, 1, String(share))
    assert.equal(model.parent, parent)
    assert.equal(part.material.transparent, false)
  }
})

test('only visible solid meshes with ordinary depth and finite geometry enter the display', () => {
  for (const change of [
    part => { part.material.transparent = true },
    part => { part.material.alphaHash = true },
    part => { part.material.vertexColors = true; part.geometry.setAttribute('color', new Float32BufferAttribute(new Float32Array(96), 4)) },
    part => { part.material.depthWrite = false },
    part => { part.material.color.r = NaN },
    part => { part.material.map = new Texture() },
    part => { part.material = new ShaderMaterial() },
    part => { part.visible = false },
    part => { part.geometry.attributes.normal.setX(0, NaN) },
    part => { part.geometry.index.setX(0, 100000) },
    part => { part.add(new PointLight()) },
    part => { part.parent.children.push(part) },
  ]) {
    const item = fixture(), errors = []
    change(item.projector.model.children[0])
    roomItem(item, 'hall', (source, error) => errors.push(error.message))
    assert.equal(errors.length, 1, String(change))
  }
})

test('bad projector descriptions fall back at load even without a slide', () => {
  for (const projector of [false, null, [], 'blue', { color: new Color(-1, 0, 0) }, { color: '#ffffff' }]) {
    const errors = []
    const room = roomItem({ root: new Group(), projector }, 'hall', (source, error) => errors.push(error.message))
    assert.equal(errors.length, 1, String(projector))
    assert.equal(room.projector, undefined)
  }
})

test('a late first load of the same room cannot replace the current projector', async () => {
  const first = Promise.withResolvers()
  const current = fixture(), old = fixture()
  let calls = 0, freed = 0
  old.projector.model.children[0].geometry.addEventListener('dispose', () => freed++)
  const place = holder({
    parent: new Group(), report: assert.fail, onDrop: room => room.release(),
    create: async source => roomItem(++calls === 1 ? await first.promise : current, source, assert.fail),
  })
  const hall = { addon: 'hall', source: 'one' }
  const pending = place.set(hall, 0)
  await place.set({ addon: 'construct' }, 1)
  await place.set(hall, 2)
  first.resolve(old)
  await pending
  assert.equal(freed, 1)
  assert.ok(place.item.root === current.root)
})

test('a broken disposal listener cannot block the next room or leak the other resources', async () => {
  const item = fixture(), errors = []
  const part = item.projector.model.children[0]
  let freed = false
  part.material.addEventListener('dispose', () => { throw new Error('jammed') })
  part.geometry.addEventListener('dispose', () => { freed = true })
  const place = holder({
    parent: new Group(), report: assert.fail, onDrop: room => room.release(),
    create: async source => roomItem(item, source, (id, error) => errors.push(error.message)),
  })
  await place.set({ addon: 'hall', source: 'one' }, 0)
  await place.set({ addon: 'construct' }, 1)
  assert.ok(!place.item && freed)
  assert.deepEqual(errors, ['Projector: jammed'])
})

test('two loaded rooms cannot own the same projector geometry', () => {
  const first = fixture(), second = fixture(), errors = []
  second.projector.model.children[0].geometry = first.projector.model.children[0].geometry
  const room = roomItem(first, 'hall', assert.fail)
  const next = roomItem(second, 'studio', (id, error) => errors.push([id, error.message]))
  assert.ok(!next.projector)
  assert.equal(errors[0][0], 'studio')
  room.update({}, 1)
  assert.ok(room.projector)
  room.release()
})
