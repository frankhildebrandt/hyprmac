import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { parse } from 'ultrahtml'
import { querySelector as find } from 'ultrahtml/selector'

const base = 'https://frankhildebrandt.github.io/hyprmac/'
const page = (path) => parse(readFileSync('dist/' + path + 'index.html', 'utf8'))

test('readers can switch languages and discover both canonical homepages', () => {
  for (const [lang, path, other, label] of [
    ['de', '', 'en', 'English'],
    ['en', 'en/', 'de', 'Deutsch'],
  ]) {
    const doc = page(path)
    assert.equal(find(doc, 'html').attributes.lang, lang)
    assert.equal(find(doc, 'link[rel="canonical"]').attributes.href, base + path)
    assert.equal(find(doc, 'link[hreflang="de"]')?.attributes.href, base)
    assert.equal(find(doc, 'link[hreflang="en"]')?.attributes.href, base + 'en/')
    const link = find(doc, 'header a[hreflang]')
    assert.equal(link.attributes.lang, other)
    assert.equal(link.attributes.hreflang, other)
    assert.equal(link.attributes.href, other === 'en' ? '/hyprmac/en/' : '/hyprmac/')
    assert.equal(link.children[0].value.trim(), label)
  }
})

test('the English preview explains layouts, bindings and setup in English', () => {
  const doc = page('en/')
  assert.equal(find(doc, 'title').children[0].value, 'HyprMac – Dynamic tiling for macOS')
  assert.equal(find(doc, '.stage img').attributes.alt, 'Main window with a mountain sunset')
  assert.equal(find(doc, '.start').attributes.href, '/hyprmac/en/docs/')
  assert.equal(find(doc, '.config a').attributes.href, '/hyprmac/en/docs/lua/')
  assert.equal(find(doc, '.agent-link').attributes.href, '/hyprmac/en/agents/#mcp')
  assert.match(readFileSync('dist/en/index.html', 'utf8'), /Each new window splits a tile\./)
})

test('copy buttons offer localized labels and clipboard feedback', () => {
  const button = find(page('en/'), '#copy-code button')
  assert.equal(button.attributes['aria-label'], 'Copy code')
  assert.equal(button.attributes['data-success'], 'Copied')
  assert.equal(button.attributes['data-failure'], 'Please copy manually')
})

test('the English setup guide is served at the docs index with localized Markdown links', () => {
  const doc = page('en/docs/')
  assert.equal(find(doc, 'article h1').children[0].value, 'Try HyprMac')
  assert.equal(
    find(doc, '.file a').attributes.href,
    'https://github.com/frankhildebrandt/hyprmac/blob/main/site/docs/en/GettingStarted.md',
  )
  assert.ok(find(doc, 'article a[href="/hyprmac/en/docs/control/#workspace-navigation"]'))
  assert.ok(
    find(
      doc,
      'article a[href="https://github.com/frankhildebrandt/hyprmac/blob/main/Examples/config.lua"]',
    ),
  )
})
