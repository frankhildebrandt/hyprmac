import assert from 'node:assert/strict'
import { test } from 'node:test'
import { output, timing } from '../src/output.mjs'

const format = { width: 1920, height: 1080, fps: 30, bitrate: 1e6 }

/** A camera whose encoder and receiver are in the hands of the test. */
function camera({ isLazy = false } = {}) {
  const log = [], added = [], sent = [], faults = []
  let take, broken
  const encode = (_, options, onPacket, onError) => {
    log.push(`open ${options.width}`)
    take = onPacket
    broken = onError
    return {
      add(time, isKey) {
        added.push([Number(time.toFixed(3)), isKey])
        if (!isLazy) onPacket({ isKey })
      },
      close: () => log.push('close'),
    }
  }
  const stage = output({}, {
    draw: () => log.push('draw'),
    send: packet => new Promise((done, failed) => sent.push({ packet, done, failed })),
    fail: error => faults.push(error.message),
  }, { encode, time: () => ({ tick: () => true, arrive: () => true }) })
  return { stage, log, added, sent, faults, tick: stage.tick, take: packet => take(packet), broken: error => broken(error) }
}

test('only the first picture stands for itself', async () => {
  const { stage, added, sent, tick } = camera()
  stage.start(format)
  for (let i = 0; i < 3; i++) {
    tick()
    sent[i].done()
    await Promise.resolve()
  }
  assert.deepEqual(added, [[0, true], [.033, false], [.067, false]])
})

test('a slow receiver costs pictures before they are compressed', async () => {
  const { stage, added, sent, tick, log } = camera()
  stage.start(format)
  for (let i = 0; i < 5; i++) tick()
  assert.equal(added.length, 2)
  assert.equal(log.filter(entry => entry === 'draw').length, 2, 'nothing is drawn in vain')
  sent[0].done()
  await Promise.resolve()
  tick()
  assert.equal(added.length, 3)
})

test('a fault ends the stream once', async () => {
  const { stage, sent, tick, faults, broken } = camera()
  stage.start(format)
  tick()
  sent[0].failed(new Error('gone'))
  await new Promise(setImmediate)
  broken(new Error('later'))
  assert.deepEqual(faults, ['gone'])
  assert.equal(stage.isRunning, false)
})

test('a new start replaces the last stream and its late packets', () => {
  const { stage, log, sent, tick, take } = camera({ isLazy: true })
  stage.start(format)
  tick()
  const late = take
  stage.stop()
  late({ isKey: true })
  assert.equal(sent.length, 0)
  assert.deepEqual(log, ['open 1920', 'draw', 'close'])
})

test('without a stream nothing is drawn', () => {
  const { stage, log, tick } = camera()
  tick()
  stage.start(format)
  stage.stop()
  tick()
  assert.deepEqual(log, ['open 1920', 'close'])
})

/** Draws of a camera with live pictures at one pace and ticks at another, which begin a little later. */
function draws({ fps, liveFps, offset, seconds = 1, until = seconds }) {
  let time = 0
  const clock = timing(fps, () => time), events = []
  for (let i = 0; i < seconds * fps; i++) events.push([offset + i * 1000 / fps, 'tick'])
  for (let i = 0; i < until * liveFps; i++) events.push([i * 1000 / liveFps, 'arrive'])
  return events.sort(([a], [b]) => a - b).filter(([at, kind]) => {
    time = at
    return clock[kind]()
  })
}

test('every live picture is drawn at once, whenever the ticks come', () => {
  for (let offset = 1; offset < 33; offset += 3) {
    const kinds = draws({ fps: 30, liveFps: 30, offset }).slice(4).map(([, kind]) => kind)
    assert.deepEqual([...new Set(kinds)], ['arrive'], `offset ${offset}`)
  }
})

test('ticks fill the gaps between slower live pictures', () => {
  for (let offset = 1; offset < 16; offset += 3) {
    const drawn = draws({ fps: 60, liveFps: 30, offset }), live = drawn.filter(([, kind]) => kind === 'arrive')
    assert.ok(live.length >= 29, `offset ${offset}`)
    assert.ok(drawn.length >= 45 && drawn.length <= 62, `${drawn.length} at offset ${offset}`)
  }
})

test('ticks go on alone after the last live picture', () => {
  const late = draws({ fps: 30, liveFps: 30, offset: 5, seconds: 2, until: 1 }).filter(([at]) => at > 1100)
  assert.ok(late.length >= 26)
})
