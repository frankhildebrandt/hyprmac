import assert from 'node:assert/strict'
import { test } from 'node:test'
import { pictures } from '../src/pictures.mjs'

/** Photos that arrive only when the test lets them. */
function library() {
  const waiting = new Map(), disposed = []
  const load = source => new Promise((resolve, reject) => waiting.set(source, { resolve, reject }))
  async function arrive(source) {
    waiting.get(source).resolve({ source, dispose: () => disposed.push(source) })
    await new Promise(setImmediate)
  }
  return { load, arrive, disposed, waiting }
}

test('a photo is available once it has loaded and freed once nobody shows it', async () => {
  const { load, arrive, disposed } = library()
  const store = pictures(assert.fail, load)
  store.use('a')
  assert.equal(store.get('a'), undefined)
  await arrive('a')
  const { source } = store.get('a')
  assert.equal(source, 'a')
  store.use(undefined)
  store.release(() => true)
  assert.deepEqual(disposed, [])
  store.release(() => false)
  assert.deepEqual(disposed, ['a'])
})

test('a photo that comes too late is never shown', async () => {
  const { load, arrive, disposed } = library()
  const store = pictures(assert.fail, load)
  store.use('a')
  store.use('b')
  await arrive('b')
  await arrive('a')
  assert.ok(store.get('b') && !store.get('a'))
  assert.deepEqual(disposed, ['a'])
})

test('a missing photo is reported and does not hold up the stage', async () => {
  const { load, waiting } = library(), problems = []
  const store = pictures((source, error) => problems.push([source, error.message]), load)
  store.use('a')
  waiting.get('a').reject(new Error('gone'))
  await store.settled()
  assert.deepEqual(problems, [['a', 'gone']])
})
