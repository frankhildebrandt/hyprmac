import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Box3, PerspectiveCamera, Scene, Vector3 } from 'three'
import { pageOf } from '../src/effects/page.mjs'
import { confetti } from '../src/effects/confetti.mjs'
import { snow } from '../src/effects/snow.mjs'
import { durations, effects } from '../src/effects/effects.mjs'
import { accompany } from '../src/room/accompany.mjs'
import { spotlight } from '../src/effects/spotlight.mjs'

const camera = new PerspectiveCamera(26, 1.6)
camera.position.set(0, 1, 6)
camera.updateMatrixWorld()
const subject = { mark: new Vector3(), height: 1.5 }
const cue = (name, serial = 1) => ({ name, serial })

function show() {
  const scene = new Scene(), playing = effects(scene)
  const particles = time => {
    playing.draw(time, camera, subject, 900)
    return scene.children.length
  }
  return { ...playing, particles }
}

test('an effect plays once and leaves nothing behind', () => {
  for (const name of ['confetti', 'fireworks', 'sparkle', 'snow']) {
    const { set, particles } = show()
    set(undefined, 0)
    set(cue(name), 5)
    assert.ok(particles(5.5) > 0, name)
    set(cue(name), 6)
    assert.equal(particles(5 + durations[name]), 0, name)
    set(cue(name, 2), 30)
    assert.ok(particles(30.5) > 0, name)
  }
})

test('an effect from before the start stays silent', () => {
  const { set, particles } = show()
  set(cue('confetti', 3), 5)
  assert.equal(particles(5.5), 0)
})

test('another effect may start while the last one is still playing', () => {
  const { set, particles } = show()
  set(undefined, 0)
  set(cue('confetti'), 1)
  set(cue('fireworks', 2), 2)
  assert.equal(particles(2.5), 2)
  set(cue('fireworks', 3), 3)
  assert.equal(particles(3.2), 3)
})

test('paper knows where the display stands in the picture', () => {
  const box = new Box3(new Vector3(.5, .5, -.1), new Vector3(1.5, 1.5, 0))
  const [left, bottom, right, top] = pageOf(box, camera)
  assert.ok(left > 0 && left < right && right < 1 && Math.abs(bottom + top) < 1e-9 && top > .3)
  const [far, , near] = pageOf(new Box3(), camera)
  assert.ok(far > near)
})

test('flakes and paper both turn faint in front of the display', () => {
  for (const create of [snow, confetti]) {
    const { object, draw } = create(camera, subject), covered = [-.5, -.4, .6, .7]
    draw(1, 500, covered)
    const { uniforms, vertexShader } = (object.material ?? object.children[0].material)
    assert.deepEqual(uniforms.page.value.toArray(), covered)
    assert.match(vertexShader, /tint\.a \*= beside/)
  }
})

test('a light on the figure walks along, one on something else stays', () => {
  const spot = (targetX, targetZ) => ({ x: 2, y: 4, z: 3, targetX, targetY: .8, targetZ })
  const lit = { ambient: .4, spots: [spot(0, 0), spot(3, -2)] }
  const { spots, ambient } = accompany(lit, { x: 2.5, z: 1 })
  assert.deepEqual(spots, [{ ...spot(2.5, 1), x: 4.5, z: 4 }, spot(3, -2)])
  assert.equal(ambient, .4)
})

test('the pulse only has an age while it runs', () => {
  const { set, pulse } = show()
  set(undefined, 0)
  assert.equal(pulse(1), undefined)
  set(cue('pulse'), 2)
  assert.equal(pulse(2.5), .5)
  assert.equal(pulse(2 + durations.pulse), undefined)
})

test('the spotlight searches in the dark, finds the figure and gives the light back', () => {
  const room = { ambient: 1, spots: [{ id: 'key', intensity: 1 }, { id: 'rim', intensity: .5 }] }
  const at = age => spotlight(room, age, subject)
  assert.deepEqual(at(0), room)
  assert.deepEqual(at(durations.spotlight), room)
  const searching = at(1.2), found = at(4)
  assert.ok(searching.ambient < .3 && searching.spots.length <= 3)
  const beams = found.spots.filter(({ id }) => id.startsWith('follow'))
  assert.equal(beams.length, 2)
  for (const beam of beams) assert.ok(Math.hypot(beam.targetX, beam.targetZ) < .1 && beam.intensity > .8)
  assert.ok(searching.spots.some(({ id, targetX }) => id.startsWith('follow') && Math.abs(targetX) > .5))
})
