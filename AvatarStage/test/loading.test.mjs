import assert from 'node:assert/strict'
import { test } from 'node:test'
import { loadingSign } from '../src/loading.mjs'

test('the sign stays until everything has arrived or failed', async () => {
  let isShown = false
  const waitFor = loadingSign({ classList: { toggle: (_, isOn) => { isShown = isOn } } })
  const works = Array.from({ length: 2 }, () => Promise.withResolvers())
  const first = waitFor(works[0].promise), second = waitFor(works[1].promise)
  assert.equal(isShown, true)
  works[0].resolve('chair')
  assert.equal(await first, 'chair')
  assert.equal(isShown, true)
  works[1].reject(new Error('no model'))
  await assert.rejects(second)
  assert.equal(isShown, false)
})
