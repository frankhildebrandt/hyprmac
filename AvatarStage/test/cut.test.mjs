import assert from 'node:assert/strict'
import { test } from 'node:test'
import { cutter, rest } from '../src/cut.mjs'

/** A stage that writes down what it shows and how far its time has come. */
function set() {
  const log = [], live = {
    time: 0,
    draw(time) {
      assert.ok(time >= this.time, `${time} after ${this.time}`)
      this.time = time
    },
    show(state, time) { log.push([time, state]) },
    settled: async () => {}, postpone: seconds => log.push(seconds),
  }
  return { log, live, show: cutter(live).show }
}
const cue = serial => ({ name: 'wave', serial })
const scene = (cut, gesture, more) => ({ cut, avatar: { x: cut, gesture: gesture && cue(gesture) }, ...more })

test('a usual change begins at its time', async () => {
  const { log, show } = set(), [first, next] = [scene(1, 1), scene(1, 2)]
  assert.equal(await show(first, 3), 3)
  assert.equal(await show(next, 4), 4)
  assert.deepEqual(log, [[3, first], [4, next]])
})

test('a cut lets the stage come to rest before anybody sees it', async () => {
  const { log, live, show } = set(), next = scene(1, 2, { effect: cue(1), speech: { serial: 5 } })
  await show(scene(undefined, 1), 3)
  assert.equal(await show(next, 4), 4 + rest)
  assert.ok(live.time > 4 + rest - 1)
  const [, prepared, postponed, seen] = log
  assert.deepEqual(prepared, [4, { ...next, avatar: { x: 1, gesture: cue(1) }, effect: undefined, speech: undefined }])
  assert.deepEqual([postponed, seen], [rest, [4 + rest, next]])
})

test('words that go on through a cut are not spoken again', async () => {
  const { log, show } = set(), speech = { serial: 5 }
  await show(scene(undefined, 1, { speech }), 0)
  await show(scene(1, 1, { speech }), 1)
  assert.deepEqual(log[1][1].speech, speech)
})

test('without a scene before it nothing has to be cut', async () => {
  const { log, show } = set()
  assert.equal(await show(scene(7), 2), 2)
  assert.equal(log.length, 1)
})
