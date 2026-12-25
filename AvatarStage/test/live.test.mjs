import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Texture } from 'three'
import { free } from '../src/addon/free.mjs'
import { presence } from '../src/presenter/live.mjs'
import { outlineOf, usual } from '../src/presenter/outline.mjs'

const width = 96, height = 54

/** A head of 20 points above shoulders of 60. More draws further opaque points. */
function matte({ top, center, more = () => false }) {
  const isPerson = (x, y) => y >= top && Math.abs(x + .5 - center) < (y < top + 20 ? 10 : 30)
  return { width, values: Uint8Array.from({ length: width * height }, (_, i) => {
    const x = i % width, y = Math.floor(i / width)
    return isPerson(x, y) || more(x, y) ? 255 : 0
  }) }
}

const near = (actual, expected, message = '') => assert.ok(Math.abs(actual - expected) < .02, `${message} ${actual}`)

test('the head tells where the person is', () => {
  const { top, center } = outlineOf(matte({ top: 12, center: 40 }))
  near(top, 12 / height)
  near(center, 40 / width)
})

test('the thin arm of a microphone above the head does not count', () => {
  const { top } = outlineOf(matte({ top: 12, center: 40, more: x => x > 70 && x < 74 }))
  near(top, 12 / height)
})

test('an empty picture has no head', () => {
  assert.equal(outlineOf({ width, values: new Uint8Array(width * height) }), undefined)
})

test('a single wrong look does not move the person', () => {
  const looks = [.2, .21, .9, .2, .19].map(top => ({ top, center: .5 }))
  assert.deepEqual(usual(looks), { top: .2, center: .5 })
})

/** The live figure with a camera that shows what the test puts into view. */
function live() {
  const texture = Object.assign(new Texture(), { image: { width: 1920, height: 2160 } }), view = { person: undefined }, painted = []
  let camera, stopped = 0, now = 0, aligned = Infinity
  const matteOf = () => view.person ? matte(view.person) : { width, values: new Uint8Array(width * height) }
  const item = presence('avatar://stage/live', { texture, paint: frame => painted.push(frame), matte: matteOf }, (_, show) => {
    camera = show
    return () => { stopped += 1 }
  }, () => now)
  const look = { values: { style: 'natural' }, previous: { style: 'natural' }, since: Infinity }
  function at(time, since = aligned) {
    aligned = since
    item.update({ step: { yaw: 0 }, calls: { look, align: { since } } }, time)
  }
  const show = (count = 60) => { for (let i = 0; i < count; i++) camera(`picture ${i}`); at(0) }
  const mesh = item.root.getObjectByName('Person')
  const head = ({ top }) => mesh.position.y + mesh.scale.y * (.5 - top / height)
  return { item, view, painted, at, show, mesh, head, wait(time) { now += time; at(0) }, get stopped() { return stopped } }
}

test('the desk stands there at once and the person appears in place', () => {
  const { item, view, show, mesh, head } = live()
  assert.ok(item.root.getObjectByName('Desk'))
  show()
  assert.equal(mesh.visible, false, 'nobody is in the picture')
  view.person = { top: 12, center: 40 }
  show(1)
  assert.equal(mesh.visible, false, 'one look is not enough')
  show()
  assert.ok(mesh.visible)
  near(head(view.person), 1.46, 'head at')
  near(mesh.position.x + mesh.scale.x * (40 / width - .5), 0, 'head beside the mark by')
})

test('somebody who leans forward keeps the size until align', () => {
  const { view, at, show, mesh, head } = live()
  view.person = { top: 12, center: 40 }
  show()
  at(0)
  const { y } = mesh.scale
  view.person = { top: 4, center: 48 }
  show()
  assert.equal(mesh.scale.y, y)
  at(5, 0)
  show()
  assert.notEqual(mesh.scale.y, y)
  near(head(view.person), 1.46, 'head at')
  const aligned = mesh.scale.y
  view.person = { top: 20, center: 48 }
  at(6, 1)
  show()
  assert.equal(mesh.scale.y, aligned, 'one call aligns once')
})

test('without new pictures the desk stays empty until they are back', () => {
  const { view, show, mesh, wait, painted } = live()
  view.person = { top: 12, center: 40 }
  show()
  wait(500)
  assert.ok(mesh.visible, 'a short gap does not matter')
  wait(600)
  assert.equal(mesh.visible, false, 'nobody stays frozen after the camera has stopped')
  show(1)
  assert.ok(mesh.visible, 'the place is already known')
  assert.equal(painted.length, 61)
})

test('the camera ends with the figure', () => {
  const camera = live()
  free(camera.item.root)
  assert.equal(camera.stopped, 1)
})
