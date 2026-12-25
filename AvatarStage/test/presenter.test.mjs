import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Box3, PerspectiveCamera, Texture, Vector3 } from 'three'
import { sizeOf } from '../src/addon/size.mjs'
import { body, framing } from '../src/camera.mjs'
import { presenter } from '../src/presenter/presenter.mjs'
import { stand } from '../src/presenter/stand.mjs'

const near = (actual, expected, message) => assert.ok(Math.abs(actual - expected) < 1e-9, `${message ?? ''} ${actual}`)

test('whoever is cut off by the lower edge sits behind a desk that hides it', () => {
  const { hasDesk, x, y, width, height } = stand({ top: .1, bottom: 1, center: .4, hasDesk: true, aspect: 1.5 })
  assert.ok(hasDesk)
  near(y + .9 * height, 1.46, 'head at')
  near(y, .56, 'lower edge at')
  near(width, 1.5 * height)
  near(x + (.4 - .5) * width, 0, 'head beside the mark by')
})

test('a person who ends above the lower edge still ends behind the desk', () => {
  const { y, height } = stand({ top: .2, bottom: .7, center: .5, hasDesk: true, aspect: 1.5 })
  near(y + .3 * height, .56, 'lower end at')
  near(y + .8 * height, 1.46, 'head at')
})

test('a person far away becomes as large as one close by', () => {
  const at = top => { const { y, height } = stand({ top, bottom: 1, center: .5, hasDesk: true, aspect: 1.5 }); return y + (1 - top) * height }
  near(at(.6), at(.05))
})

test('whoever is visible down to the feet stands on the floor without a desk', () => {
  const { hasDesk, y, height } = stand({ top: .1, bottom: .9, center: .5, hasDesk: false, aspect: .5625 })
  assert.equal(hasDesk, false)
  near(y + .1 * height, 0, 'feet at')
  near(y + .9 * height, 1.5, 'head at')
})

/** A recording of ten seconds that remembers which moment it shows. */
test('only somebody behind a desk fades out at the lower end', () => {
  const place = { top: .1, bottom: .8, center: .5, aspect: 1.5 }
  const { fade: [from, to], height } = stand({ ...place, hasDesk: true })
  near(from, .2)
  near((to - from) * height, .07)
  assert.ok(stand({ ...place, hasDesk: false }).fade[1] <= 0)
})

test('the person hides the lights behind them that are drawn later', async () => {
  const shield = (await recorded()).item.root.getObjectByName('Shield')
  assert.ok(shield.material.depthWrite && !shield.material.colorWrite)
})

async function recorded({ hasDesk = true } = {}) {
  const texture = Object.assign(new Texture(), { image: { width: 1500, height: 2000 }, seconds: 10, settled: async () => true })
  texture.play = time => { texture.shown = time }
  let fail
  const item = await presenter('take.clip', { top: .1, bottom: hasDesk ? 1 : .9, center: .5, hasDesk }, async (_, report) => { fail = report; return texture })
  const natural = { values: { style: 'natural' }, previous: { style: 'natural' }, since: Infinity }
  const calls = since => ({ play: { since }, seek: { since: Infinity, values: { at: 0 } }, pause: { since: Infinity }, look: natural })
  const at = (time, since, more) => item.update({ step: { yaw: 0 }, ...more, calls: { ...calls(since), ...more?.calls } }, time)
  return { item, texture, at, fail: error => fail(error) }
}

test('the recording waits at its beginning, plays by the clock and stops at its end', async () => {
  const { texture, at } = await recorded()
  at(100, Infinity)
  assert.equal(texture.shown, 0)
  at(103, 3)
  assert.equal(texture.shown, 3)
  at(150, 50)
  assert.equal(texture.shown, 10)
})

test('a hard cut moves the clock of the stage but not the recording', async () => {
  const { item, texture, at } = await recorded()
  at(4, 4)
  item.postpone(10)
  at(14, 14)
  assert.equal(texture.shown, 4)
  at(20, 0)
  assert.equal(texture.shown, 0)
  at(22, 2)
  assert.equal(texture.shown, 2, 'the next start is on time')
})

test('a recording that starts with a hard cut begins with its first picture', async () => {
  const { item, texture, at } = await recorded()
  at(5, Infinity)
  at(5, 0)
  at(15, 10)
  item.postpone(10)
  at(15, 10)
  assert.equal(texture.shown, 0)
})

test('the recording goes to a chosen second and plays from there', async () => {
  const { texture, at } = await recorded()
  const seek = since => ({ calls: { seek: { since, values: { at: 6 } } } })
  at(10, 5, seek(1))
  assert.equal(texture.shown, 7)
  at(12, 1, seek(3))
  assert.equal(texture.shown, 1, 'a later play begins again')
  at(20, Infinity, seek(9))
  assert.equal(texture.shown, 10)
})

test('a pause keeps the picture until the next start', async () => {
  const { item, texture, at } = await recorded()
  const paused = (since, seek = Infinity) => ({ calls: { pause: { since }, seek: { since: seek, values: { at: 6 } } } })
  at(8, 8, paused(5))
  assert.equal(texture.shown, 3)
  item.postpone(4)
  at(30, 30, paused(27))
  assert.equal(texture.shown, 3, 'a hard cut changes nothing')
  at(31, 31, paused(1, 1))
  assert.equal(texture.shown, 6, 'both at once show the chosen picture')
  at(33, 33, paused(3, 2))
  assert.equal(texture.shown, 8, 'the next start goes on')
})

test('the look changes softly', async () => {
  const { item, at } = await recorded()
  const { hologram } = item.root.getObjectByName('Person').material.uniforms
  const look = since => ({ calls: { look: { values: { style: 'hologram' }, previous: { style: 'natural' }, since } } })
  at(0, Infinity)
  assert.equal(hologram.value, 0)
  at(1, Infinity, look(.4))
  assert.ok(hologram.value > 0 && hologram.value < 1)
  at(2, Infinity, look(Infinity))
  assert.equal(hologram.value, 1)
})

test('a flat person keeps facing the audience', async () => {
  const { item, at } = await recorded()
  at(0, Infinity, { step: { yaw: 90 } })
  near(item.root.getObjectByName('Front').rotation.y, -Math.PI / 2)
})

test('a recording that cannot be decoded is an error of the figure', async () => {
  const { at, fail } = await recorded()
  fail(new Error('broken'))
  assert.throws(() => at(0, Infinity), /broken/)
})

test('the camera makes room for the desk', async () => {
  const { item } = await recorded(), { min, max } = new Box3().setFromObject(item.root.getObjectByName('Desk'))
  const space = body({ x: 0, z: 0, reach: item.reach }, item.height)
  assert.ok(space.min.x <= min.x + 1e-6 && space.max.x >= max.x - 1e-6)
  assert.equal((await recorded({ hasDesk: false })).item.root.getObjectByName('Desk'), undefined)
})

test('the empty part of the picture takes no space from the props', async () => {
  const { item } = await recorded(), [left, , , right] = sizeOf(item.root)
  near(left, -item.reach)
  near(right, item.reach)
})

test('a wide figure is seen from further away', () => {
  const wheel = { id: 'wheel', box: new Box3(new Vector3(.8, 0, 0), new Vector3(1.2, 1, .2)) }
  const distance = reach => {
    const camera = new PerspectiveCamera(), view = framing(camera)
    view.set('auto', 0)
    view.place({ x: 0, z: 0, reach }, 0, 1, 1.5, [wheel])
    return camera.position.length()
  }
  assert.ok(distance(1.2) > distance(undefined))
})
