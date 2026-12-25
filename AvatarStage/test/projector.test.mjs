import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Box3, Scene, Vector3 } from 'three'
import { display } from '../src/display/display.mjs'

const subject = new Vector3(.35, 0, -.2)
const load = async () => ({ image: { width: 1920, height: 1080 }, dispose() {} })
const close = (x, y) => assert.ok(Math.abs(x - y) < 1e-6, 'Expected ' + x + ' to equal ' + y)

async function show(size, side = 'right', aspect = 1.7, mark = subject, room) {
  const scene = new Scene(), screen = display(scene, assert.fail, load)
  const draw = time => screen.draw(time, mark, { height: 1.5 }, { aspect, room })
  const slide = { source: 'slide', size, side, zoom: 1 }
  screen.set(slide)
  await screen.settled()
  draw(0)
  draw(2)
  const panel = scene.getObjectByName('Display')
  assert.ok(panel?.visible)
  return { screen, panel, slide, draw }
}

test('the whole fan joins the centre of the physical lens to the glass rim', async () => {
  for (const size of ['normal', 'large', 'cinema']) {
    for (const side of ['left', 'right']) {
      const { panel } = await show(size, side)
      const housing = panel.getObjectByName('Projector')
      assert.ok(housing?.isMesh, 'a visible projector belongs under the glass')
      const ray = panel.getObjectByName('Light fan')
      const plate = panel.getObjectByName('Glass')
      const bounds = new Box3().setFromObject(housing, true)
      close(bounds.min.y, 0)
      const start = ray.localToWorld(new Vector3(0, -.5, 0))
      const top = ray.localToWorld(new Vector3(0, .5, 0))
      const centre = bounds.getCenter(new Vector3())
      close(start.y, bounds.max.y)
      close(start.x, centre.x)
      close(start.z, centre.z)
      const glass = plate.getWorldPosition(new Vector3())
      close(top.x, glass.x)
      close(top.z, glass.z)
      close(top.y, glass.y - plate.material.uniforms.size.value.y / 2 - .014)
    }
  }
})

test('the device and light dim with the glass before disappearing together', async () => {
  const { panel, screen, draw } = await show('normal')
  const device = panel.getObjectByName('Projector'), beam = panel.getObjectByName('Light fan')
  screen.set(undefined)
  draw(3)
  draw(3.55)
  close(device.material.opacity, .5)
  close(beam.material.uniforms.alpha.value, .5)
  draw(5)
  assert.ok(!panel.visible && screen.space.isEmpty())
})

test('the compact projector floats above the figure in a tall window', async () => {
  for (const size of ['normal', 'large', 'cinema']) {
    const { panel } = await show(size, 'left', .68)
    const projector = panel.getObjectByName('Projector')
    const box = new Box3().setFromObject(projector, true)
    assert.ok(box.min.y > 1.5 && box.max.y < 1.84)
    const bottom = panel.getObjectByName('Light fan').localToWorld(new Vector3(0, -.5, 0))
    close(bottom.y, box.max.y)
    close(bottom.x, subject.x)
  }
})

test('automatic framing keeps the entire casing through a change in size', async () => {
  const { panel, screen, draw, slide } = await show('normal', 'left')
  screen.set({ ...slide, size: 'cinema' })
  for (let frame = 0; frame <= 24; frame++) {
    draw(3 + frame / 20)
    const device = panel.getObjectByName('Projector')
    const volume = new Box3().setFromObject(device, true)
    assert.ok(screen.boxes().some(({ box }) => box.containsBox(volume)))
    assert.ok(screen.space.min.y > .18, 'the slide retains its own framing')
  }
})

test('when a growing slide moves above the figure the projector clears the head first', async () => {
  const { panel, screen, draw, slide } = await show('normal', 'right', 1)
  screen.set({ ...slide, size: 'large' })
  const device = panel.getObjectByName('Projector')
  let previous = device.getWorldPosition(new Vector3())
  for (let frame = 0; frame <= 72; frame++) {
    draw(3 + frame / 60)
    const here = device.getWorldPosition(new Vector3())
    const box = new Box3().setFromObject(device, true)
    assert.ok(box.min.x > subject.x + .42 || box.min.y > 1.5)
    assert.ok(here.distanceTo(previous) < .15)
    previous = here
  }
})

test('outside the walking area the source travels with the glass', async () => {
  const edge = { minX: -1.04, maxX: 1.04, minZ: -.02 }
  const { screen, panel } = await show('normal', 'left', 1.7, new Vector3(), edge)
  assert.ok(screen.foreground === panel, 'keep the display clear of the cabin')
  const box = new Box3().setFromObject(panel.getObjectByName('Projector'), true)
  assert.ok(box.min.y > .45 && box.max.y < .74)
  const open = await show('large', 'left', 1.7, new Vector3(), { minX: -5, maxX: 5, minZ: -4 })
  assert.equal(open.screen.foreground, undefined)
  close(new Box3().setFromObject(open.panel.getObjectByName('Projector')).min.y, 0)
})

test('the floor shadow stays on the ground and the lens glow follows the power of the glass', async () => {
  const { panel, screen, draw } = await show('normal', 'left')
  const shadow = panel.getObjectByName('Contact shadow'), glow = panel.getObjectByName('Lens glow')
  assert.ok(shadow?.visible && glow?.visible)
  assert.ok(shadow.getWorldPosition(new Vector3()).y < .01)
  screen.set(undefined)
  draw(3)
  draw(3.55)
  close(glow.material.uniforms.alpha.value, .5)
  close(shadow.material.uniforms.alpha.value, .5)
  const high = await show('normal', 'left', .68)
  assert.equal(high.panel.getObjectByName('Contact shadow').visible, false)
})

const gallery = { minX: -5, maxX: 5, minZ: -1 }

test('a large display ten centimetres past the gallery limit opens fully suspended', async () => {
  const scene = new Scene(), screen = display(scene, assert.fail, load)
  screen.set({ source: 'slide', size: 'large', side: 'right', zoom: 1 })
  await screen.settled()
  for (const time of [0, 2]) {
    screen.draw(time, subject, { height: 1.5 }, { aspect: 1.7, room: gallery })
    const projector = scene.getObjectByName('Projector')
    close(projector.getWorldPosition(new Vector3()).y, .42 - .23)
  }
})

test('the projector lifts and lands smoothly as the room changes around an open slide', async () => {
  const { screen, panel } = await show('normal')
  const device = panel.getObjectByName('Projector')
  const cabin = { minX: -1, maxX: 1, minZ: -.25 }
  let previous = 0
  for (const [start, room] of [[3, cabin], [5, gallery]]) {
    for (let frame = 0; frame <= 90; frame++) {
      screen.draw(start + frame / 60, subject, { height: 1.5 }, { aspect: 1.7, room })
      const height = device.getWorldPosition(new Vector3()).y
      assert.ok(Math.abs(height - previous) < .025, 'jump at ' + (start + frame / 60))
      previous = height
    }
    if (room === cabin) assert.ok(previous > .45)
    else close(previous, 0)
  }
})

test('the contact shadow fades on the floor while the projector rises', async () => {
  const { screen, panel } = await show('large')
  const shadow = panel.getObjectByName('Contact shadow')
  for (const time of [3, 3.45]) screen.draw(time, subject, { height: 1.5 }, { aspect: 1.7, room: gallery })
  assert.ok(shadow.visible)
  close(shadow.getWorldPosition(new Vector3()).y, .003)
  close(shadow.material.uniforms.alpha.value, .5)
  close(panel.getObjectByName('Glass').material.uniforms.alpha.value, 1)
  screen.draw(5, subject, { height: 1.5 }, { aspect: 1.7, room: gallery })
  assert.ok(!shadow.visible)
})

test('a projector outside the walking area leaves a cropped picture together with its slide', async () => {
  const room = { minX: -1, maxX: 1, minZ: 1, maxZ: 2 }
  const { screen, panel, draw } = await show('large', 'right', .5625, subject, room)
  assert.equal(screen.foreground, panel)
  for (const time of [2.1, 4]) screen.draw(time, subject, { height: 1.5 }, { aspect: .5625, room, isCropped: true })
  assert.equal(panel.visible, false)
  assert.equal(screen.foreground, undefined)
  for (const time of [4.1, 6]) draw(time)
  assert.equal(screen.foreground, panel)
})
