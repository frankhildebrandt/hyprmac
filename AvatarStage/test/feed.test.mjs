import assert from 'node:assert/strict'
import { test } from 'node:test'
import { feed, packets } from '../src/movie/feed.mjs'

const packet = (kind, ...data) => new Uint8Array([0, 0, 0, data.length, kind, ...data])
const turn = () => new Promise(done => setImmediate(done))

test('packets arrive whole however their bytes are cut', () => {
  const bytes = [...packet(2, 1, 9, 9, 9), ...packet(1, 7), ...packet(0), ...packet(0, 8, 8)]
  for (const size of [1, 2, 6, 100]) {
    const taken = [], read = packets((kind, data) => taken.push([kind, ...data]))
    for (let i = 0; i < bytes.length; i += size) read(new Uint8Array(bytes.slice(i, i + size)))
    assert.deepEqual(taken, [[2, 1, 9, 9, 9], [1, 7], [0], [0, 8, 8]])
  }
})

test('a length of more than one byte counts', () => {
  const data = new Uint8Array(70000).fill(3), taken = []
  packets((kind, { length }) => taken.push([kind, length]))(new Uint8Array([0, 1, 17, 112, 0, ...data]))
  assert.deepEqual(taken, [[0, 70000]])
})

/** A camera whose connections the test opens and ends. */
function camera({ decode } = {}) {
  const seen = [], connections = [], pauses = []
  let closed = 0
  const open = async (_, { signal }) => {
    const connection = Promise.withResolvers()
    connections.push(connection)
    signal.addEventListener('abort', () => connection.reject(new Error('aborted')))
    return connection.promise
  }
  const stop = feed('avatar://stage/live', frame => seen.push(frame), {
    open, pause: () => new Promise(done => pauses.push(done)),
    decode: decode ?? (show => ({ take: (_, data) => show(data[0]), close: () => { closed += 1 } })),
  })
  function answer() {
    let body
    const stream = new ReadableStream({ start(controller) { body = controller } })
    connections.at(-1).resolve({ body: stream })
    return body
  }
  return { seen, connections, pauses, answer, stop, get closed() { return closed } }
}

test('pictures appear at once and the connection comes back after a pause', async () => {
  const live = camera(), first = live.answer()
  first.enqueue(packet(1, 5))
  await turn()
  assert.deepEqual(live.seen, [5])
  first.close()
  await turn()
  assert.equal(live.closed, 1)
  assert.equal(live.connections.length, 1, 'no hurry')
  live.pauses[0]()
  await turn()
  live.answer().enqueue(packet(1, 6))
  await turn()
  assert.deepEqual(live.seen, [5, 6])
  live.stop()
})

test('without BetterCam it tries again', async () => {
  const live = camera()
  live.connections[0].reject(new Error('nobody there'))
  await turn()
  live.pauses[0]()
  await turn()
  assert.equal(live.connections.length, 2)
  live.stop()
})

test('a picture that cannot be decoded begins a new connection', async () => {
  const live = camera({ decode: () => ({ take() { throw new Error('late') }, close() {} }) })
  live.answer().enqueue(packet(0, 1))
  await turn()
  assert.deepEqual([live.seen, live.pauses.length], [[], 1])
  live.stop()
})

test('nothing follows after the end', async () => {
  const live = camera()
  live.stop()
  await turn()
  assert.deepEqual([live.seen, live.connections.length, live.pauses.length], [[], 1, 0])
})
