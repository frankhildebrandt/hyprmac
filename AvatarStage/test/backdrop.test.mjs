import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Scene } from 'three'
import { backdrop } from '../src/room/backdrop.mjs'

const wall = () => backdrop(new Scene())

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
