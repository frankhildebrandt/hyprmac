import assert from 'node:assert/strict'
import { test } from 'node:test'
import { film } from '../src/film/film.mjs'
import { Scene, Vector3 } from 'three'
import { display } from '../src/display/display.mjs'
import { standing } from '../src/display/solid.mjs'
import { track } from '../src/display/track.mjs'

const slide = (projection, side = 'right') => ({ source: 'a', side, zoom: 1, projection })

test('only an actual opening selects a projection, including the latest queued slide', () => {
  const show = track()
  show.set(slide('tiles'), 0)
  show.set({ ...slide('line'), point: { x: .3, y: .2 }, zoom: 2, size: 'large' }, .3)
  show.set({ ...slide('scan'), source: 'b', transition: 'wipe' }, .5)
  assert.equal(show.at(.6).projection, 'tiles')
  assert.equal(show.at(.6).effect, 'wipe')
  show.set(undefined, .7)
  show.set(slide('line'), .8)
  show.set(slide('scan'), .9)
  assert.equal(show.at(1.7).projection, 'tiles')
  assert.equal(show.at(1.81).projection, 'scan')
})

test('closing freezes the opening mask at every interruption and runs its own clock', () => {
  for (const style of ['unfold', 'scan', 'tiles', 'line']) {
    for (const time of [0, .05, .3, .81, 1.49, 1.6, 3]) {
      const show = track()
      show.set(slide(style), 0)
      const before = show.at(time)
      assert.equal(before.reveal, Math.min(time / 1.6, 1))
      show.set(slide('line', 'left'), time)
      assert.equal(show.at(time).retire, 0)
      const middle = show.at(time + .55)
      assert.equal(middle.reveal, before.reveal)
      assert.equal(middle.projection, style)
      assert.ok(Math.abs(middle.retire - .5) < 1e-8)
      assert.equal(show.at(time + 1.1).reveal, 0)
    }
  }
})

test('solid bars only emerge after the reveal and sink before the glass breaks up', () => {
  const show = track()
  show.set(slide('tiles'), 0)
  const depth = time => standing(show.at(time)).emerged
  assert.equal(depth(1.2), 0)
  assert.ok(depth(1.48) > 0)
  assert.equal(depth(1.6), 1)
  show.set(undefined, 2)
  assert.equal(depth(2), 1)
  assert.ok(depth(2.1) > 0 && depth(2.1) < 1)
  assert.equal(depth(2.2), 0)
})

test('the lens lights first and remains after fan and glass', async () => {
  const scene = new Scene()
  const screen = display(scene, assert.fail, async () => ({ image: { width: 160, height: 90 }, dispose() {} }))
  const lamp = scene.getObjectByName('Lens glow').material.uniforms.lamp
  const fan = scene.getObjectByName('Light fan')
  const glass = scene.getObjectByName('Glass')
  const draw = time => {
    screen.draw(time, new Vector3(), 1.5, { aspect: 1.6 })
    return [lamp.value > .1, fan.visible, glass.visible]
  }
  screen.set(slide('scan'))
  await screen.settled()
  assert.deepEqual(draw(0), [false, false, false])
  assert.deepEqual(draw(.08), [true, false, false])
  assert.ok(scene.getObjectByName('Projector').material.opacity > .1)
  assert.deepEqual(draw(.18), [true, true, false])
  assert.deepEqual(draw(.4), [true, true, true])
  screen.set(undefined)
  draw(2)
  assert.deepEqual(draw(2.94), [true, true, false])
  assert.deepEqual(draw(3.03), [true, false, false])
  assert.deepEqual(draw(3.09), [false, false, false])
})

test('film and live begin a ready slide at the cue even between frames', async () => {
  for (const fps of [12, 30, 60]) {
    const scene = new Scene()
    const screen = display(scene, assert.fail, async () => ({ image: { width: 160, height: 90 }, dispose() {} }))
    const live = {
      resize() {},
      draw: time => screen.draw(time, new Vector3(), 1.5, { aspect: 1.6 }),
      show: (state, time) => screen.set(state, undefined, undefined, time),
      settled: screen.settled,
    }
    const camera = film(live, () => ({ add() {}, take() {} }))
    await camera.open(undefined, { width: 640, height: 400, fps })
    await camera.shoot([[slide('scan'), .23]], 0, fps / 3 + 1)
    const power = scene.getObjectByName('Projector').material.opacity
    live.show(undefined, 20)
    live.draw(20)
    live.draw(25)
    live.show(slide('scan'), 25.23)
    await live.settled()
    live.draw(25.23)
    live.draw(25 + 1 / 3)
    assert.ok(Math.abs(scene.getObjectByName('Projector').material.opacity - power) < 1e-8, fps + ' fps')
  }
})

test('remove and set between consecutive draws still finish the old projection', async () => {
  const scene = new Scene()
  const screen = display(scene, assert.fail, async () => ({ image: { width: 160, height: 90 }, dispose() {} }))
  const draw = time => screen.draw(time, new Vector3(), 1.5, { aspect: 1.6 })
  screen.set(slide('unfold'), undefined, undefined, 0)
  await screen.settled()
  draw(0)
  draw(2)
  screen.set(undefined, undefined, undefined, 2.01)
  screen.set(slide('line'), undefined, undefined, 2.02)
  await screen.settled()
  draw(2.56)
  assert.ok(Math.abs(scene.getObjectByName('Projector').material.opacity - .5) < 1e-8)
  draw(3.12)
  assert.equal(scene.getObjectByName('Glass').visible, false)
})

test('a later update cannot change an opening that started between draws', () => {
  const show = track()
  show.set(slide('unfold'), 0)
  show.set(slide('scan', 'left'), 2)
  show.set(slide('tiles', 'left'), 3.2)
  assert.equal(show.at(3.21).projection, 'scan')
})

test('resizing across portrait keeps the interrupted front anchored on its original edge', async () => {
  const scene = new Scene()
  const screen = display(scene, assert.fail, async () => ({ image: { width: 160, height: 90 }, dispose() {} }))
  const draw = (time, aspect) => screen.draw(time, new Vector3(), 1.5, { aspect })
  screen.set(slide('unfold'))
  await screen.settled()
  draw(0, 1.6)
  draw(.65, 1.6)
  const origin = scene.getObjectByName('Glass').material.uniforms.origin.value
  const edge = origin.clone()
  screen.set(undefined)
  draw(.65, 1.6)
  draw(.75, .6)
  assert.deepEqual(origin, edge)
})

test('a late image cancels the queued slide before the next projection begins', async () => {
  const scene = new Scene()
  const texture = { image: { width: 160, height: 90 }, dispose() {} }
  let finish
  const screen = display(scene, assert.fail, source => source === 'late'
    ? new Promise(resolve => { finish = resolve }) : texture)
  const draw = time => screen.draw(time, new Vector3(), 1.5, { aspect: 1.6 })
  screen.set(slide('unfold'), undefined, undefined, 0)
  await screen.settled()
  draw(0)
  screen.set(slide('scan', 'left'), undefined, undefined, 2)
  draw(2)
  screen.set({ ...slide('line', 'left'), source: 'late' }, undefined, undefined, 2.4)
  draw(3.35)
  assert.equal(screen.side, undefined)
  finish(texture)
  await screen.settled()
  draw(3.36)
  assert.equal(screen.side, 'left')
  assert.equal(scene.getObjectByName('Glass').visible, false)
})

test('the closing deadline belongs to the new opening with and without film lead', () => {
  for (const lead of [0, 10, 3600]) {
    const show = track()
    show.set(slide('unfold'), lead)
    show.set(slide('scan', 'left'), lead + .6)
    show.set(slide('unfold', 'left'), lead + 1.7)
    assert.equal(show.at(lead + 2).projection, 'scan')
  }
})

test('changing sides closes at the cue even while the next texture loads', async () => {
  const scene = new Scene()
  const texture = { image: { width: 160, height: 90 }, dispose() {} }
  let finish
  const screen = display(scene, assert.fail, source => source === 'late'
    ? new Promise(resolve => { finish = resolve }) : texture)
  const draw = time => screen.draw(time, new Vector3(), 1.5, { aspect: 1.6 })
  screen.set(slide('unfold'), undefined, undefined, 0)
  await screen.settled()
  draw(0)
  screen.set({ ...slide('scan', 'left'), source: 'late' }, undefined, undefined, 2)
  draw(2.5)
  finish(texture)
  await screen.settled()
  draw(2.6)
  draw(3.1)
  assert.equal(screen.side, 'left')
})

test('a cropped picture withdraws an upright display with its beam and its lens', async () => {
  const scene = new Scene()
  const screen = display(scene, assert.fail, async () => ({ image: { width: 160, height: 90 }, dispose() {} }))
  const draw = (time, isCropped) => screen.draw(time, new Vector3(), 1.5, { aspect: .6, isCropped })
  screen.set(slide('scan'))
  await screen.settled()
  draw(0)
  draw(3)
  const { power, retire, lamp } = scene.getObjectByName('Light fan').material.uniforms
  const levels = () => [power, lamp].map(({ value }) => value)
  assert.deepEqual([...levels(), retire.value], [1, 1, 0])
  draw(3, true)
  draw(3.4, true)
  assert.ok(retire.value > 0 && retire.value < 1)
  assert.ok(levels().every(level => level < 1))
  draw(5, true)
  assert.equal(scene.getObjectByName('Display').visible, false)
  draw(5)
  draw(7)
  assert.deepEqual([...levels(), retire.value], [1, 1, 0])
})
