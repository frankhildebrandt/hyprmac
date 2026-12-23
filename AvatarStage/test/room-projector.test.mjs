import assert from 'node:assert/strict'
import { test } from 'node:test'
import {
  Box3, BoxGeometry, Color, Float32BufferAttribute, Group, Mesh, MeshBasicMaterial,
  PointLight, Scene, ShaderMaterial, Texture, Vector3,
} from 'three'
import { holder } from '../src/addon/holder.mjs'
import { roomItem } from '../src/addon/room-item.mjs'
import { display } from '../src/display/display.mjs'

const load = async () => ({ image: { width: 1920, height: 1080 }, dispose() {} })
const slide = { source: 'slide', size: 'normal', side: 'right', zoom: 1 }

async function stage() {
  const scene = new Scene(), screen = display(scene, assert.fail, load)
  screen.set(slide)
  await screen.settled()
  const draw = (projector, time = 2, aspect = 1.7, space) => screen.draw(time, new Vector3(), aspect, 1.5, space, projector)
  draw(undefined, 0)
  return { draw, screen, find: name => scene.getObjectByName(name) }
}

test('the built-in lens, glow and rays follow the room colour and return to cyan', async () => {
  const { draw, find } = await stage()
  const lens = find('Projector').geometry.attributes.color
  const original = lens.array.slice()
  const color = new Color(1, 0, 0)
  const projector = { color }
  draw(projector)
  assert.equal(lens.getY(lens.count - 1), 0)
  assert.equal(find('Lens glow').material.uniforms.gleam.value.getHex(), 0xff0000)
  assert.ok(find('Light fan').material.uniforms.tint.value.equals(color))
  color.setRGB(0, .5, .25)
  draw(projector, 3)
  assert.equal(lens.getY(lens.count - 1), .5)
  assert.ok(find('Light fan').material.uniforms.tint.value.equals(color))
  draw(undefined, 4)
  assert.deepEqual(lens.array, original)
  assert.deepEqual(find('Light fan').material.uniforms.tint.value.toArray(), [.11, .88, 1])
})

test('bad projector colour is reported once without stopping the room clock', async () => {
  const { draw, find } = await stage()
  const color = new Color(1, 0, 0), root = new Group(), errors = []
  const room = {
    root, projector: { color },
    update(calls, time) {
      root.position.x = time
      if (time >= 3) color.g = NaN
    },
  }
  const place = holder({
    parent: new Group(), report: assert.fail,
    create: async source => roomItem(room, source, (id, error) => errors.push([id, error.message])),
  })
  await place.set({ addon: 'hall', source: 'room' }, 0)
  for (const time of [2, 3, 4]) {
    place.update({}, time)
    draw(place.item.projector, time)
    const tint = find('Light fan').material.uniforms.tint.value
    assert.deepEqual(tint.toArray(), time < 3 ? [1, 0, 0] : [.11, .88, 1])
  }
  assert.equal(root.position.x, 4)
  assert.equal(errors.length, 1)
  assert.equal(errors[0][0], 'room')
  assert.match(errors[0][1], /projector.*color/i)
})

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

function fixture() {
  const part = new Mesh(new BoxGeometry(.32, .08, .22), new MeshBasicMaterial())
  part.name = 'Bronze'
  part.position.y = .04
  const projector = { model: new Group().add(part), outlet: new Vector3(0, .08, 0) }
  return { root: new Group(), projector }
}

test('the stage frames the room casing and joins its outlet to the glass at every size', async () => {
  for (const size of ['normal', 'large', 'cinema']) {
    const { draw, find, screen } = await stage()
    const { projector } = roomItem(fixture(), 'hall', assert.fail)
    screen.set({ ...slide, size })
    await screen.settled()
    for (const [time, aspect, space] of [[2, 1.7], [4, 1.7], [5, .7], [6, 1.7, { minZ: 0 }], [8, 1.7, { minZ: 0 }]]) {
      draw(projector, time, aspect, space)
      const model = find('Bronze')
      assert.ok(model)
      const outlet = model.localToWorld(new Vector3(0, .04, 0))
      const beam = find('Light fan'), plate = find('Glass')
      assert.ok(beam.localToWorld(new Vector3(0, -.5, 0)).distanceTo(outlet) < 1e-6)
      const rim = plate.getWorldPosition(new Vector3())
      rim.y -= plate.material.uniforms.size.value.y / 2 + .014
      assert.ok(beam.localToWorld(new Vector3(0, .5, 0)).distanceTo(rim) < 1e-6)
      const bounds = new Box3().setFromObject(model, true)
      assert.ok(screen.boxes().some(({ box }) => box.containsBox(bounds)))
      assert.equal(bounds.min.y > .05, time === 5 || time === 8)
      assert.equal(find('Contact shadow').visible, time !== 5 && time !== 8)
      assert.equal(Boolean(find('Projector')?.visible), false)
    }
    screen.set(undefined)
    draw(projector, 9)
    draw(projector, 9.55)
    assert.ok(Math.abs(find('Bronze').material.opacity - .5) < 1e-6)
    assert.ok(find('Bronze').material.transparent && find('Bronze').material.depthTest)
  }
})

test('an offset outlet sits under the fan without changing the model transform', async () => {
  const { draw, find } = await stage()
  const item = fixture(), { model, outlet } = item.projector
  outlet.set(.04, .08, -.02)
  draw(roomItem(item, 'hall', assert.fail).projector)
  const start = find('Light fan').localToWorld(new Vector3(0, -.5, 0))
  assert.ok(start.distanceTo(model.localToWorld(outlet.clone())) < 1e-6)
  assert.ok(model.position.equals(new Vector3()))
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

test('after an update breaks the static projector the next frames keep the room and use cyan', async () => {
  for (const change of [
    p => { p.outlet.y = NaN },
    p => { p.model = new Group() },
    p => { p.model.children[0].position.x = 2 },
    p => { p.model.children[0].material = null },
    p => { p.model.children[0].material.color.b = NaN },
    p => { p.model.children[0].material.transparent = false },
    p => { p.model.children[0].material.colorWrite = false },
    p => { p.model.children[0].geometry.deleteAttribute('position') },
    p => { p.model.children[0].layers.disableAll() },
    p => { p.model.children[0].geometry.attributes.position.needsUpdate = true },
    (p, root) => root.add(p.model),
  ]) {
    const { draw, find } = await stage()
    const item = fixture(), errors = []
    const { projector, root } = item
    const room = roomItem(item, 'hall', (source, error) => errors.push(error.message))
    draw(room.projector)
    item.update = (calls, time) => {
      root.position.x = time
      if (time === 3) change(projector, root)
    }
    for (const time of [3, 4]) {
      room.update({}, time)
      draw(room.projector, time)
    }
    assert.equal(errors.length, 1, String(change))
    assert.ok(find('Projector').visible && !find('Bronze'))
    assert.equal(root.position.x, 4)
    assert.equal(root.children.length, 0)
  }
})

test('switching rooms frees the old housing once even with the display closed', async () => {
  const { draw, screen, find } = await stage()
  const item = fixture(), part = item.projector.model.children[0]
  const released = []
  for (const resource of [part.material, part.geometry]) {
    resource.addEventListener('dispose', () => released.push(resource))
  }
  const place = holder({
    parent: new Group(), report: assert.fail, onDrop: room => room.release(),
    create: async source => roomItem(item, source, assert.fail),
  })
  await place.set({ addon: 'hall', source: 'one' }, 0)
  draw(place.item.projector)
  screen.set(undefined)
  draw(place.item.projector, 3)
  draw(place.item.projector, 5)
  await place.set({ addon: 'construct' }, 6)
  assert.equal(find('Bronze'), undefined)
  assert.equal(released.length, 2)
  assert.equal(new Set(released).size, 2)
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

test('a broken world transform falls back before the renderer receives the frame', async () => {
  const { draw, find } = await stage()
  const item = fixture(), errors = []
  const room = roomItem(item, 'hall', (id, error) => errors.push(error.message))
  item.projector.model.updateMatrixWorld = () => { throw new Error('broken transform') }
  draw(room.projector)
  assert.deepEqual(errors, ['Projector: broken transform'])
  assert.ok(find('Projector').visible && !find('Bronze'))
})

test('only a room housing needs the foreground on an unobstructed floor', async () => {
  const { draw, find, screen } = await stage()
  const { projector } = roomItem(fixture(), 'hall', assert.fail)
  draw(projector)
  assert.ok(screen.foreground === find('Display'))
  assert.ok(find('Contact shadow').visible)
  assert.ok(Math.abs(new Box3().setFromObject(find('Bronze')).min.y) < 1e-6)
  draw({ color: new Color() })
  assert.equal(screen.foreground, undefined)
})

test('even a throwing room update cannot leave a broken material on the display', async () => {
  const { draw, find } = await stage()
  const item = fixture(), errors = []
  item.update = () => {
    item.projector.model.children[0].material = null
    throw new Error('room failed')
  }
  const report = (source, error) => errors.push(error.message)
  const place = holder({ parent: new Group(), report, create: async source => roomItem(item, source, report) })
  await place.set({ addon: 'hall', source: 'one' }, 0)
  place.update({}, 2)
  assert.ok(!place.item.projector)
  draw(place.item.projector)
  assert.ok(find('Projector').visible && !find('Bronze'))
  assert.match(errors[0], /^Projector:/)
  assert.equal(errors[1], 'room failed')
})

test('the glow uses display RGB while the fan, lens and room share linear RGB', async () => {
  const { draw, find } = await stage()
  const color = new Color(.25, .5, .75)
  draw({ color })
  const glow = find('Lens glow').material.uniforms.gleam.value
  assert.ok(Math.abs(glow.r - .537099) < .00001)
  assert.ok(Math.abs(glow.g - .735357) < .00001)
  assert.ok(Math.abs(glow.b - .880825) < .00001)
  assert.deepEqual(find('Light fan').material.uniforms.tint.value.toArray(), [.25, .5, .75])
  draw()
  assert.deepEqual(glow.toArray(), [.025, .89, 1])
})

test('the room housing stays out of the scene between frames while other add-ons warm up', async () => {
  const { draw, find, screen } = await stage()
  const { projector } = roomItem(fixture(), 'hall', assert.fail)
  for (const time of [2, 3]) {
    draw(projector, time)
    screen.render(() => assert.ok(find('Bronze')))
    assert.ok(!find('Bronze'))
  }
})
