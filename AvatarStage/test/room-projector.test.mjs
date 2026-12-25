import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Box3, Color, Group, Scene, Vector3 } from 'three'
import { fixture } from './projector-fixture.mjs'
import { holder } from '../src/addon/holder.mjs'
import { roomItem } from '../src/addon/room-item.mjs'
import { display } from '../src/display/display.mjs'

const load = async () => ({ image: { width: 1920, height: 1080 }, dispose() {} })
const slide = { source: 'slide', size: 'normal', side: 'right', zoom: 1 }

async function stage() {
  const scene = new Scene(), screen = display(scene, assert.fail, load)
  screen.set(slide)
  await screen.settled()
  const draw = (projector, time = 2, aspect = 1.7, space) => screen.draw(time, new Vector3(), { height: 1.5 }, { aspect, room: space, projector })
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
  const item = fixture(), latest = new Map()
  item.update = () => {
    item.projector.model.children[0].material = null
    throw new Error('room failed')
  }
  const report = (source, error) => latest.set(source, error.message)
  const place = holder({ parent: new Group(), report, create: async source => roomItem(item, source, report) })
  await place.set({ addon: 'hall', source: 'one' }, 0)
  place.update({}, 2)
  assert.ok(!place.item.projector)
  draw(place.item.projector)
  assert.ok(find('Projector').visible && !find('Bronze'))
  assert.match(latest.get('one'), /Projector: .*model/)
  assert.match(latest.get('one'), /room failed/)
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

test('a persistent error elsewhere in the scene leaves the room projector in service', async () => {
  const { draw, find, screen } = await stage()
  const room = roomItem(fixture(), 'hall', assert.fail)
  draw(room.projector)
  const fault = new Error('prop failed')
  assert.throws(() => screen.render(() => { throw fault }), fault)
  draw(room.projector, 3)
  screen.render(() => assert.ok(find('Bronze') && !find('Projector').visible))
})
