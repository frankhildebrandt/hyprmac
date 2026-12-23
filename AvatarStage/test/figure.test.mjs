import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Box3 } from 'three'
import { framing, shots } from '../src/camera.mjs'
import { figure } from '../src/figure/figure.mjs'
import { gestures } from '../src/motion/gestures.mjs'
import { rest } from '../src/motion/pose.mjs'
import { PerspectiveCamera, Vector3 } from 'three'

test('the standing figure touches the floor and has the expected height', () => {
  const { root, update } = figure()
  update({ pose: rest })
  const { min, max } = new Box3().setFromObject(root, true)
  assert.ok(Math.abs(min.y) < .01, 'soles at ' + min.y)
  assert.ok(max.y > 1.4 && max.y < 1.75, 'height ' + max.y)
})

test('every gesture and mouth shape produces finite geometry', () => {
  const { root, update } = figure()
  for (const beats of Object.values(gestures)) {
    for (const [, pose] of beats) {
      update({ pose })
      const { min, max } = new Box3().setFromObject(root, true)
      assert.ok([...min, ...max].every(Number.isFinite))
    }
  }
})

test('a narrow window still shows the whole figure in each full framing', () => {
  const camera = new PerspectiveCamera()
  const view = framing(camera)
  for (const aspect of [.4, 1, 2.2]) {
    view.place({ x: 1, z: -1 }, 0, aspect)
    camera.updateMatrixWorld()
    for (const [x, y] of [[-.45, 0], [.45, 0], [0, 1.65]]) {
      const point = new Vector3(1 + x, y, -1).project(camera)
      assert.ok(Math.abs(point.x) < 1 && Math.abs(point.y) < 1, aspect + ' ' + x + ' ' + y)
    }
  }
})

test('a framing change ends in the requested shot', () => {
  const camera = new PerspectiveCamera()
  const view = framing(camera)
  view.set('close', 0)
  view.place({ x: 0, z: 0 }, 10, 1)
  const near = camera.position.length()
  view.set('wide', 10)
  view.place({ x: 0, z: 0 }, 20, 1)
  assert.ok(camera.position.length() > near * 2)
  assert.deepEqual(Object.keys(shots), ['auto', 'full', 'half', 'close', 'wide', 'side'])
})

test('the framing follows the height of another figure', () => {
  const camera = new PerspectiveCamera()
  const view = framing(camera)
  view.place({ x: 0, z: 0 }, 0, 1, 1.9)
  camera.updateMatrixWorld()
  const top = new Vector3(0, 1.9, 0).project(camera), floor = new Vector3(0, 0, 0).project(camera)
  assert.ok(top.y < 1 && top.y > .7 && floor.y > -1, top.y + ' ' + floor.y)
})
