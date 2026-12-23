import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Color, Group, Scene, Vector3 } from 'three'
import { holder } from '../src/addon/holder.mjs'
import { roomItem } from '../src/addon/room-item.mjs'
import { display } from '../src/display/display.mjs'

const load = async () => ({ image: { width: 1920, height: 1080 }, dispose() {} })
const slide = { source: 'slide', size: 'normal', side: 'right', zoom: 1 }

async function stage() {
  const scene = new Scene(), screen = display(scene, assert.fail, load)
  screen.set(slide)
  await screen.settled()
  const draw = (projector, time = 2) => screen.draw(time, new Vector3(), 1.7, 1.5, undefined, projector)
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
  for (const name of ['Lens glow', 'Light fan']) {
    assert.ok(find(name).material.uniforms[name === 'Lens glow' ? 'gleam' : 'tint'].value.equals(color))
  }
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
