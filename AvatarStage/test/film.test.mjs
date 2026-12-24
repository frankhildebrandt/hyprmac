import assert from 'node:assert/strict'
import { test } from 'node:test'
import { film } from '../src/film/film.mjs'

const format = { width: 640, height: 360, fps: 10, bitrate: 1e6 }

/** A stage that writes down what happens, with times since the beginning of the film. */
function studio({ late = () => false } = {}) {
  const log = [], frames = []
  let drawn, start
  const live = {
    resize: (width, height) => log.push(`resize ${width}x${height}`),
    draw(time) {
      assert.ok(drawn === undefined || time >= drawn, `${time} after ${drawn}`)
      drawn = time
    },
    show(state, time) {
      if (start !== undefined) log.push(`${state} ${(time - start).toFixed(2)}`)
    },
    settled: async () => late(drawn - start),
    postpone() {},
  }
  const encode = options => {
    log.push(`encode ${options.width} ${options.fps}`)
    return {
      add: async index => frames.push([index, Number((drawn - start).toFixed(3))]),
      take: () => frames.map(([index]) => index), finish: async () => log.push('finish'),
    }
  }
  const camera = film(live, encode)
  async function open() {
    await camera.open({ avatar: {} }, format)
    start = drawn
  }
  return { camera, open, log, frames, get drawn() { return drawn } }
}

test('the opening has come to rest before the first picture', async () => {
  const set = studio()
  await set.open()
  assert.deepEqual(set.log, ['resize 640x360', 'encode 640 10'])
  assert.ok(set.drawn >= 8)
})

test('every picture shows the stage at its own time', async () => {
  const set = studio()
  await set.open()
  await set.camera.shoot([], 0, 3)
  await set.camera.shoot([], 3, 2)
  assert.deepEqual(set.frames, [[0, 0], [1, .1], [2, .2], [3, .3], [4, .4]])
})

test('a state begins at its own time and is in the next picture', async () => {
  const set = studio()
  await set.open()
  await set.camera.shoot([['a', 0], ['b', .15], ['c', .2]], 0, 2)
  assert.deepEqual(set.log.slice(2), ['a 0.00'])
  await set.camera.shoot([], 2, 1)
  assert.deepEqual(set.log.slice(2), ['a 0.00', 'b 0.15', 'c 0.20'])
})

test('a change after the last picture of a portion is in the first one of the next', async () => {
  const set = studio()
  await set.open()
  await set.camera.shoot([['a', .95], ['b', .9999999999]], 0, 10)
  assert.deepEqual(set.log.slice(2), [])
  await set.camera.shoot([['c', 1]], 10, 1)
  assert.deepEqual(set.log.slice(2), ['a 0.95', 'b 1.00', 'c 1.00'])
})

test('a cut takes no time in the film', async () => {
  const set = studio()
  await set.open()
  await set.camera.shoot([[{ cut: 1, avatar: {} }, .1]], 0, 3)
  const [before, after, last] = set.frames.map(([, time]) => time)
  assert.equal(before, 0)
  assert.ok(after > 5 && Math.abs(last - after - .1) < 1e-6)
})

test('a movie that is late gets another picture before it is filmed', async () => {
  let draws = 0
  const live = { resize() {}, show() {}, draw() { draws++ }, settled: async () => true }
  const camera = film(live, () => ({ add: async () => {}, take: () => [], finish: async () => {} }))
  await camera.open('opening', format)
  draws = 0
  await camera.shoot([], 0, 3)
  assert.equal(draws, 6)
})
