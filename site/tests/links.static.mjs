import { test } from 'node:test'
import assert from 'node:assert/strict'
import { existsSync, globSync, readFileSync } from 'node:fs'
import { pathToFileURL } from 'node:url'
import { ui } from '../src/ui.ts'
import { agentText } from '../src/agentText.ts'
import { projectLink } from '../src/links.ts'

test('GettingStarted is the documentation index in each language', () => {
  assert.equal(
    projectLink('GettingStarted.md#bauen-und-starten', 'de'),
    '/hyprmac/docs/#bauen-und-starten',
  )
  assert.equal(
    projectLink('GettingStarted.md#build-and-launch', 'en'),
    '/hyprmac/en/docs/#build-and-launch',
  )
})

test('English Markdown links stay local except for repository files', () => {
  assert.equal(projectLink('../README.md', 'de'), '/hyprmac/')
  assert.equal(projectLink('../../../README.md', 'en'), '/hyprmac/en/')
  assert.equal(
    projectLink('BrowserInteraction.md#pins', 'en'),
    '/hyprmac/en/docs/browser-interaction/#pins',
  )
  assert.equal(
    projectLink('../../../Examples/config.lua', 'en'),
    'https://github.com/frankhildebrandt/hyprmac/blob/main/Examples/config.lua',
  )
})

test('both languages supply the same nonempty UI and agent text keys', () => {
  function compare(de, en) {
    assert.deepEqual(Object.keys(de).sort(), Object.keys(en).sort())
    for (const [key, value] of Object.entries(de)) {
      if (typeof value === 'string') {
        assert.ok(value.trim() && en[key].trim(), key)
      } else compare(value, en[key])
    }
  }
  compare(ui.de, ui.en)
  compare(agentText.de, agentText.en)
})

test('links to repository files also resolve in the Markdown source on GitHub', () => {
  for (const file of globSync(['../Docs/*.md', 'docs/en/*.md'])) {
    const source = readFileSync(file, 'utf8')
    for (const [, href] of source.matchAll(/\]\((\.\.\/[^)\s]+)/g)) {
      assert.ok(existsSync(new URL(href, pathToFileURL(file))), file + ' → ' + href)
    }
  }
})
