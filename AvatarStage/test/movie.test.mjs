import assert from 'node:assert/strict'
import { test } from 'node:test'
import { parse } from '../src/movie/clip.mjs'
import { player } from '../src/movie/player.mjs'

/** Ten frames per second for three seconds, a key frame every second, two frames of reordering. */
function movie() {
  const samples = []
  for (let i = 0; i < 30; i += 3) for (const place of [i + 2, i, i + 1]) {
    samples.push({ time: place / 10, isKey: place % 30 === 2 && i % 9 === 0, size: 1, data: place })
  }
  samples[0] = { ...samples[0], isKey: true }
  return { seconds: 3, samples }
}

/** A decoder that returns frames in the order of their time and keeps the last two until it is flushed. */
function laboratory() {
  const log = { open: 0, decoded: 0, resets: 0 }
  function createDecoder(clip, output) {
    let waiting = []
    log.resets++
    const release = keep => {
      waiting.sort((a, b) => a.time - b.time)
      while (waiting.length > keep) {
        const { time } = waiting.shift()
        log.open++
        output({ time, close: () => log.open-- })
      }
    }
    return {
      decode(sample) { log.decoded++; waiting.push(sample); release(2) },
      async flush() { await undefined; release(0) }, close() { waiting = [] },
    }
  }
  return { log, createDecoder }
}

function theater() {
  const { log, createDecoder } = laboratory(), painted = []
  const shown = player(movie(), frame => painted.push(frame.time), createDecoder)
  return { shown, log, painted, async at(time) { shown.show(time); await shown.settled(); shown.show(time); return painted.at(-1) } }
}

test('every time has its own picture, forwards and backwards', async () => {
  const { at } = theater()
  for (const [time, frame] of [[0, 0], [.05, 0], [.1, .1], [1.24, 1.2], [2.95, 2.9], [9, 2.9], [.55, .5], [2.1, 2.1]]) {
    assert.equal(await at(time), frame, 'at ' + time)
  }
})

test('a movie tells whether its picture of this time still has to be painted', async () => {
  const { shown } = theater()
  shown.show(1.5)
  assert.equal(await shown.settled(), false)
  shown.show(2.9)
  assert.equal(await shown.settled(), true)
  shown.show(2.9)
  assert.equal(await shown.settled(), false)
})

test('a running movie decodes each frame once and keeps only a few of them', async () => {
  const { at, log } = theater()
  for (let time = 0; time < 2.5; time += 1 / 60) {
    await at(time)
    assert.ok(log.open < 8, 'open ' + log.open)
  }
  assert.equal(log.resets, 1)
  assert.ok(log.decoded <= 30)
})

test('the same frame is painted only once', async () => {
  const { at, painted } = theater()
  await at(.3)
  const { length } = painted
  await at(.32)
  await at(.35)
  assert.equal(painted.length, length)
})

test('a clip is a line of JSON and the frames behind it', () => {
  const head = JSON.stringify({ codec: 'avc1.64000a', description: 'AQI=', width: 4, height: 2, seconds: 1, samples: [{ time: 0, isKey: true, size: 2 }, { time: .5, isKey: false, size: 1 }] })
  const bytes = new Uint8Array([...new TextEncoder().encode(head + '\n'), 7, 8, 9])
  const clip = parse(bytes.buffer)
  assert.deepEqual([...clip.description], [1, 2])
  assert.deepEqual(clip.samples.map(({ data }) => [...data]), [[7, 8], [9]])
})
