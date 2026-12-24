import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Scene, Texture } from 'three'
import { backdrop, falling } from '../src/room/backdrop.mjs'

const holo = { backdrop: 'holodeck', duration: 2 }
const white = { backdrop: '#ffffff', duration: 1 }
const picture = (source, crop = {}) => ({ source, x: .5, y: .5, zoom: 1, duration: 2, texture: textures(source), ...crop })
const known = new Map()
function textures(source) {
  if (!known.has(source)) known.set(source, Object.assign(new Texture(), { image: { width: 1600, height: 1000 } }))
  return known.get(source)
}

/** A wall and everything that it has photographed before it fell. */
function wall(look = { ...white, duration: 0 }) {
  const shots = [], sheet = backdrop(new Scene(), undefined, keep => shots.push(keep))
  sheet.set(look, -9)
  sheet.tick(-9, 1)
  const at = time => {
    sheet.tick(time, 1)
    const { fall, progress, grid, base, photo } = sheet.uniforms
    return { fall: fall.value, progress: progress.value, grid: grid.value, photo: photo.value, base: '#' + base.value.getHexString() }
  }
  return { ...sheet, sheet, shots, at }
}
const standing = -1

test('the wall starts as an empty holodeck', () => {
  const sheet = backdrop(new Scene())
  sheet.tick(0, 1)
  assert.ok(sheet.mesh.visible && !sheet.isChanging && sheet.uniforms.grid.value === 1)
})

test('the wall of the holodeck stands still and only makes room for a mark far behind', () => {
  const sheet = backdrop(new Scene())
  const at = time => { sheet.tick(time, 1); return sheet.uniforms.wallZ.value }
  sheet.stand({ x: 0, z: 0 }, 0)
  const usual = at(0)
  for (const z of [2, .5, -.8]) {
    sheet.stand({ x: 1, z }, 10)
    assert.ok(at(10) === usual && at(20) === usual, 'mark at ' + z)
  }
  sheet.stand({ x: 0, z: -4 }, 30)
  assert.ok(at(30) === usual && at(40) <= -5.5, 'glides behind the mark')
  sheet.stand({ x: 0, z: 0 }, 50)
  assert.equal(at(60), usual)
})

test('the empty holodeck is there at once, only the last look falls apart in front of it', () => {
  for (const [look, photo] of [[white], [white, picture('bay', { duration: 0 })]]) {
    const { sheet, set, shots, at } = wall()
    set({ ...look, duration: 0 }, 0, photo)
    set(holo, 10)
    assert.equal(shots.length, 1)
    const begins = at(10), half = at(10 + falling / 2), over = at(10 + falling)
    assert.deepEqual([begins.fall, begins.grid, begins.progress, begins.photo], [0, 1, 1, null])
    assert.ok(half.fall === .5 && half.progress === 1 && sheet.mesh.visible)
    assert.ok(over.fall === standing && !sheet.isChanging)
  }
})

test('a new look builds up in front of the holodeck, where nothing has to fall', () => {
  const { sheet, set, shots, at } = wall({ ...holo, duration: 0 })
  set({ backdrop: '#102030', duration: 2 }, 10)
  const half = at(11)
  assert.deepEqual([half.fall, half.progress, half.base, shots.length], [standing, .5, '#102030', 0])
  at(12)
  assert.equal(sheet.isChanging, false)
})

test('a new look follows as soon as the last one has fallen, within the requested time', () => {
  const { sheet, set, shots, at, clearAt } = wall()
  set({ backdrop: '#102030', duration: 2 }, 10)
  assert.equal(shots.length, 1)
  const fallen = clearAt()
  assert.ok(fallen > 10.8 && fallen < 11.4)
  assert.equal(at(fallen - .01).progress, 0)
  assert.ok(at(fallen).fall === standing && at(fallen + .3).progress > 0)
  assert.ok(sheet.isChanging)
  at(12)
  assert.equal(sheet.isChanging, false)
})

test('another choice during the fall only replaces what follows', () => {
  const { sheet, set, shots, at, clearAt } = wall()
  set({ backdrop: '#102030', duration: 2 }, 0)
  const fallen = clearAt()
  set({ backdrop: '#aa0000', duration: 2 }, .5)
  assert.deepEqual([shots.length, clearAt()], [1, fallen])
  assert.equal(at(3).base, '#aa0000')
  assert.equal(sheet.isChanging, false)
})

test('a look that is still building up falls as well', () => {
  const { set, shots, at } = wall({ ...holo, duration: 0 })
  set({ backdrop: '#102030', duration: 2 }, 0)
  at(1)
  set(holo, 1)
  assert.equal(shots.length, 1)
  assert.deepEqual([at(1.1).grid, at(1.1).progress], [1, 1])
})

test('a change without duration applies at once, even during a change', () => {
  const { sheet, set, at } = wall()
  set({ backdrop: '#102030', duration: 2 }, 0)
  set({ backdrop: '#aa0000', duration: 0 }, 1)
  assert.deepEqual([at(1).base, at(1).progress, at(1).fall, sheet.isChanging], ['#aa0000', 1, standing, false])
})

test('a room falls together with the wall, even if the wall stays the same', () => {
  const { set, shots, at, clearAt } = wall({ ...holo, duration: 0 }), room = {}
  set({ ...holo, duration: 0 }, 5, undefined, room)
  assert.deepEqual(shots, [room])
  assert.deepEqual([at(5).fall, clearAt()], [0, 5 + falling])
  set({ ...holo, duration: 0 }, 5.1)
  assert.equal(shots.length, 1)
  assert.ok(at(5.2).fall > 0)
})

test('a wall that stays the same builds up again after a room has fallen in front of it', () => {
  const { sheet, set, at, clearAt } = wall()
  set({ ...white, duration: 0 }, 5, undefined, {})
  assert.equal(at(clearAt()).progress, 0)
  assert.ok(at(clearAt() + .3).progress < 1)
  at(clearAt() + 1)
  assert.equal(sheet.isChanging, false)
})

test('a photo is free as soon as it falls', () => {
  const { sheet, set, uses, at } = wall(), bay = picture('bay')
  set(white, 0, bay)
  assert.deepEqual([at(2).photo, sheet.isChanging], [bay.texture, false])
  assert.deepEqual(sheet.uniforms.crop.value.toArray(), [.5, .5, 1, 1.6])
  set(white, 3)
  assert.ok(!uses(bay.texture) && at(3.1).fall > 0)
})

test('another crop of the same photo glides without a fall', () => {
  const { sheet, set, shots } = wall()
  set(white, 0, picture('bay'))
  sheet.tick(2, 1)
  set(white, 4, picture('bay', { zoom: 2, y: .2 }))
  sheet.tick(5, 1)
  assert.equal(sheet.uniforms.crop.value.z, 1.5)
  sheet.tick(6, 1)
  assert.deepEqual(sheet.uniforms.crop.value.toArray(), [.5, .8, 2, 1.6])
  assert.ok(shots.length === 1 && !sheet.isChanging)
})

test('light and colour change under a photo without a fall', () => {
  const { sheet, set, shots } = wall()
  set(white, 0, picture('bay'))
  sheet.tick(2, 1)
  set({ backdrop: '#102030', duration: 1 }, 3, picture('bay'))
  sheet.tick(3.5, .4)
  assert.equal(shots.length, 1)
  assert.equal(sheet.uniforms.level.value, .4)
  set({ backdrop: '#102030', duration: 1 }, 4)
  sheet.tick(4, 1)
  assert.equal('#' + sheet.uniforms.base.value.getHexString(), '#102030')
})

test('of several quick photos the last one stays', () => {
  const { sheet, set, uses, at } = wall(), [a, b, c] = ['a', 'b', 'c'].map(name => picture(name))
  set(white, 0, a)
  set(white, .3, b)
  set(white, .6, c)
  assert.ok(!uses(a.texture) && !uses(b.texture) && uses(c.texture))
  assert.ok(at(4).photo === c.texture && !sheet.isChanging)
})
