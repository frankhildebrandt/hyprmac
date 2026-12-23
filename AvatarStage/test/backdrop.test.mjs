import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Scene, Texture } from 'three'
import { backdrop } from '../src/room/backdrop.mjs'

/** A wall that already shows plain white. */
function wall() {
  const sheet = backdrop(new Scene())
  sheet.set({ backdrop: '#ffffff', duration: 0 }, -9)
  sheet.tick(-9, 1)
  return sheet
}

test('the wall starts as an empty holodeck', () => {
  const sheet = backdrop(new Scene())
  sheet.tick(0, 1)
  assert.ok(sheet.visible && !sheet.sweeping && sheet.uniforms.grid.value === 1)
})

test('a new colour sweeps for the requested time', () => {
  const sheet = wall()
  sheet.set({ backdrop: '#102030', duration: 2 }, 10)
  sheet.tick(11, 1)
  assert.equal(sheet.uniforms.progress.value, .5)
  assert.equal(sheet.sweeping, true)
  sheet.tick(12, 1)
  assert.equal(sheet.sweeping, false)
})

test('a request during a sweep starts after it', () => {
  const sheet = wall()
  sheet.set({ backdrop: '#102030', duration: 2 }, 0)
  sheet.set({ backdrop: '#aa0000', duration: 1 }, 1)
  sheet.tick(2.5, 1)
  assert.equal(sheet.uniforms.progress.value, .5)
  assert.equal('#' + sheet.uniforms.base.value.getHexString(), '#aa0000')
})

test('a change without duration applies at once, even during a sweep', () => {
  const sheet = wall()
  sheet.set({ backdrop: '#102030', duration: 2 }, 0)
  sheet.set({ backdrop: '#aa0000', duration: 0 }, 1)
  sheet.tick(1, 1)
  assert.equal(sheet.sweeping, false)
  assert.equal('#' + sheet.uniforms.base.value.getHexString(), '#aa0000')
})

test('returning to the shown colour cancels the waiting one', () => {
  const sheet = wall()
  sheet.set({ backdrop: '#102030', duration: 2 }, 0)
  sheet.set({ backdrop: '#aa0000', duration: 1 }, 1)
  sheet.set({ backdrop: '#102030', duration: 1 }, 1.5)
  sheet.tick(2.5, 1)
  assert.equal(sheet.sweeping, false)
})

const white = { backdrop: '#ffffff', duration: 1 }
const picture = (source, crop = {}) => ({ source, x: .5, y: .5, zoom: 1, duration: 2, texture: textures(source), ...crop })
const known = new Map()
function textures(source) {
  if (!known.has(source)) known.set(source, Object.assign(new Texture(), { image: { width: 1600, height: 1000 } }))
  return known.get(source)
}

test('a photo arrives behind the grid and leaves the same way', () => {
  const sheet = wall(), bay = picture('bay')
  sheet.set(white, 0, bay)
  sheet.tick(1, 1)
  assert.equal(sheet.sweeping, true)
  assert.equal(sheet.uniforms.progress.value, .5)
  sheet.tick(2, 1)
  assert.equal(sheet.sweeping, false)
  assert.equal(sheet.uniforms.photo.value, bay.texture)
  assert.deepEqual(sheet.uniforms.crop.value.toArray(), [.5, .5, 1, 1.6])
  sheet.set(white, 3)
  sheet.tick(4, 1)
  assert.ok(sheet.sweeping && sheet.uses(bay.texture))
  sheet.tick(6, 1)
  assert.ok(!sheet.sweeping && !sheet.uses(bay.texture) && !sheet.uniforms.photo.value)
})

test('another crop of the same photo glides without a grid', () => {
  const sheet = wall()
  sheet.set(white, 0, picture('bay'))
  sheet.tick(2, 1)
  sheet.set(white, 4, picture('bay', { zoom: 2, y: .2 }))
  sheet.tick(5, 1)
  assert.equal(sheet.sweeping, false)
  assert.equal(sheet.uniforms.crop.value.z, 1.5)
  sheet.tick(6, 1)
  assert.deepEqual(sheet.uniforms.crop.value.toArray(), [.5, .8, 2, 1.6])
})

test('light and colour change under a photo without a grid', () => {
  const sheet = wall()
  sheet.set(white, 0, picture('bay'))
  sheet.tick(2, 1)
  sheet.set({ backdrop: '#102030', duration: 1 }, 3, picture('bay'))
  sheet.tick(3.5, .4)
  assert.equal(sheet.sweeping, false)
  assert.equal(sheet.uniforms.level.value, .4)
  sheet.set({ backdrop: '#102030', duration: 1 }, 4)
  sheet.tick(4, 1)
  assert.equal('#' + sheet.uniforms.base.value.getHexString(), '#102030')
})

test('of several quick photos the last one stays', () => {
  const sheet = wall(), [a, b, c] = ['a', 'b', 'c'].map(name => picture(name))
  sheet.set(white, 0, a)
  sheet.set(white, .5, b)
  sheet.set(white, 1, c)
  sheet.tick(1, 1)
  assert.ok(sheet.uses(a.texture) && !sheet.uses(b.texture) && sheet.uses(c.texture))
  sheet.tick(3, 1)
  assert.equal(sheet.uniforms.progress.value, .5)
  sheet.tick(4, 1)
  assert.ok(!sheet.uses(a.texture) && sheet.uniforms.photo.value === c.texture)
})

test('the empty holodeck stays after the change', () => {
  const sheet = wall()
  sheet.set({ backdrop: 'holodeck', duration: 2 }, 0)
  sheet.tick(1, 1)
  assert.equal(sheet.sweeping, true)
  sheet.tick(3, 1)
  assert.ok(!sheet.sweeping && sheet.visible)
  assert.equal(sheet.uniforms.grid.value, 1)
})

test('a photo builds up directly from the standing grid', () => {
  const sheet = wall()
  sheet.set({ backdrop: 'holodeck', duration: 0 }, 0)
  sheet.tick(0, 1)
  sheet.set({ backdrop: 'holodeck', duration: 0 }, 5, picture('bay'))
  sheet.tick(5, 1)
  assert.ok(sheet.sweeping && sheet.uniforms.progress.value >= .4)
  assert.deepEqual([sheet.uniforms.priorGrid.value, sheet.uniforms.grid.value], [1, 0])
  sheet.tick(7, 1)
  assert.equal(sheet.sweeping, false)
  sheet.set({ backdrop: 'holodeck', duration: 0 }, 8)
  sheet.tick(20, 1)
  assert.ok(sheet.uniforms.grid.value === 1 && !sheet.uniforms.photo.value)
})
