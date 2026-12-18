import { test } from 'node:test'
import assert from 'node:assert/strict'
import { projectLink } from '../src/links.ts'

test('GettingStarted is the documentation index in each language', () => {
  assert.equal(
    projectLink('GettingStarted.md#bauen-und-starten', 'de'),
    '/hyprmac/docs/#bauen-und-starten',
  )
  assert.equal(
    projectLink('GettingStarted.md#build-and-run', 'en'),
    '/hyprmac/en/docs/#build-and-run',
  )
})

test('English Markdown links stay local except for repository files', () => {
  assert.equal(projectLink('../README.md', 'en'), '/hyprmac/en/')
  assert.equal(
    projectLink('BrowserInteraction.md#pins', 'en'),
    '/hyprmac/en/docs/browser-interaction/#pins',
  )
  assert.equal(
    projectLink('../Examples/config.lua', 'en'),
    'https://github.com/frankhildebrandt/hyprmac/blob/main/Examples/config.lua',
  )
})
