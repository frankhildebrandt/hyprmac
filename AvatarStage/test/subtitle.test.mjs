import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Box3, PerspectiveCamera, Scene, Vector3 } from 'three'
import { across } from '../src/camera.mjs'
import { subtitle } from '../src/speech/subtitle.mjs'
import { surface } from './surface.mjs'

const words = { text: 'Das ist ein längerer Satz, der als Untertitel erscheint.', word: 2, presence: 1, seconds: 1, index: 0 }

/** The place of the plate from -1 at the left to 1 at the right edge of the window, and the written lines. */
function caption(aspect, figure, time = 0, shown = captions()) {
  const camera = new PerspectiveCamera(30, aspect)
  shown.draw(words, camera, figure, time)
  return shown.scene.getObjectByName('Subtitle').children[0].position.x * 2 / aspect
}
function captions() {
  const scene = new Scene(), { context } = surface()
  const shown = subtitle(scene, () => ({ getContext: () => context }))
  return { scene, draw: shown.draw }
}

test('the words stand beside a figure at the edge and below one in the middle', () => {
  assert.ok(Math.abs(caption(1.6, [-.9, -.5]) - .25) < 1e-6)
  assert.ok(Math.abs(caption(1.6, [.4, .8]) + .3) < 1e-6)
  assert.equal(caption(1.6, [-.2, .2]), 0)
  assert.equal(caption(.6, [-.9, -.5]), 0)
})

test('the words glide when the figure leaves the edge', () => {
  const shown = captions()
  caption(1.6, [-.9, -.5], 0, shown)
  const steps = [1, 1.3, 1.6, 3].map(time => caption(1.6, [-.2, .2], time, shown))
  assert.ok(Math.abs(steps[0] - .25) < 1e-6 && steps[0] > steps[1] && steps[1] > steps[2] && steps[3] === 0, steps.join())
})

test('the width of someone in the picture follows from the camera', () => {
  const camera = new PerspectiveCamera(90, 1)
  camera.position.z = 2
  const [left, right] = across(new Box3(new Vector3(-1, 0, 0), new Vector3(0, 1, 0)), camera)
  assert.ok(Math.abs(left + .5) < 1e-6 && Math.abs(right) < 1e-6)
})
