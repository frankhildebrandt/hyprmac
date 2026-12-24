import { test } from 'node:test'
import assert from 'node:assert/strict'
import { existsSync, globSync, readFileSync } from 'node:fs'
import { parse, renderSync } from 'ultrahtml'
import { querySelector as find, querySelectorAll as all } from 'ultrahtml/selector'
import { ui } from '../src/ui.ts'

const base = new URL('https://frankhildebrandt.github.io/hyprmac/')
const shared = ['agents.json', 'llms.txt', 'licenses.txt']
const chapters = (cwd) => globSync('*.md', { cwd }).sort()
const files = globSync('**/index.html', { cwd: 'dist' })
const pages = new Map(
  files.map((file) => [
    base.pathname + file.replace(/index\.html$/, ''),
    parse(readFileSync('dist/' + file, 'utf8')),
  ]),
)

test('the machine formats and licenses are published once at the project root', () => {
  for (const file of shared) {
    assert.deepEqual(globSync('**/' + file, { cwd: 'dist' }), [file])
  }
})

test('each German chapter has one translation and a route in each language', () => {
  const sources = chapters('../Docs')
  assert.deepEqual(chapters('docs/en'), sources)
  assert.equal(pages.size, 2 * (sources.length + 2))
  for (const root of ['/hyprmac/', '/hyprmac/en/']) {
    assert.ok(pages.has(root))
    assert.ok(pages.has(root + 'agents/'))
    const docs = pages.get(root + 'docs/')
    const links = find(docs, 'nav.contents')
    const routes = all(links, 'a').map((link) => link.attributes.href)
    assert.equal(routes[0], root + 'docs/')
    const names = routes.map((route) => {
      const doc = pages.get(route)
      assert.ok(doc, route)
      const source = find(doc, '.file a').attributes.href
      const folder = root === '/hyprmac/' ? 'Docs/' : 'site/docs/en/'
      assert.ok(
        source.startsWith('https://github.com/frankhildebrandt/hyprmac/blob/main/' + folder),
        source,
      )
      return source.split('/').pop()
    })
    assert.deepEqual(names.sort(), sources)
  }
})

test('translated chapters preserve every code example', () => {
  const examples = (doc) => all(doc, 'article pre').map(renderSync)
  for (const [path, doc] of pages) {
    if (!path.startsWith('/hyprmac/docs/')) continue
    const translation = pages.get(path.replace('/hyprmac/', '/hyprmac/en/'))
    assert.ok(translation, path)
    assert.deepEqual(examples(translation), examples(doc), path)
  }
})

test('every page offers the same chapter in the other language and localized metadata', () => {
  for (const [path, doc] of pages) {
    const english = path.startsWith('/hyprmac/en/')
    const relative = path.slice(english ? '/hyprmac/en/'.length : '/hyprmac/'.length)
    const other = english ? 'de' : 'en'
    const target = (english ? '/hyprmac/' : '/hyprmac/en/') + relative
    assert.equal(find(doc, 'html').attributes.lang, english ? 'en' : 'de', path)
    assert.equal(find(doc, 'link[rel="canonical"]').attributes.href, new URL(path, base).href)
    assert.equal(find(doc, 'meta[property="og:url"]').attributes.content, new URL(path, base).href)
    assert.equal(find(doc, 'link[hreflang="de"]').attributes.href, base.href + relative)
    assert.equal(find(doc, 'link[hreflang="en"]').attributes.href, base.href + 'en/' + relative)
    const link = find(doc, 'header a[hreflang]')
    assert.equal(link.attributes.lang, other)
    assert.equal(link.attributes.hreflang, other)
    assert.equal(link.attributes.href, target)
    assert.equal(link.children[0].value.trim(), english ? 'Deutsch' : 'English')
    const alternate = pages.get(target)
    assert.ok(alternate, target)
    if (relative.startsWith('docs/')) {
      const language = ui[english ? 'en' : 'de']
      const title = find(doc, 'meta[property="og:title"]').attributes.content
      const description = find(doc, 'meta[property="og:description"]').attributes.content
      assert.ok(title.endsWith(' · ' + language.guideTitle), path)
      assert.ok(description.startsWith(language.guide), path)
    }
    for (const property of ['og:title', 'og:description']) {
      const selector = 'meta[property="' + property + '"]'
      const value = find(doc, selector).attributes.content
      assert.ok(value)
      assert.notEqual(value, find(alternate, selector).attributes.content, path)
    }
  }
})

test('internal links stay in the selected language and point to published fragments', () => {
  const ids = new Map(
    Array.from(pages, ([path, doc]) => [
      path,
      new Set(all(doc, '[id]').map((node) => node.attributes.id)),
    ]),
  )
  const errors = []
  for (const [path, doc] of pages) {
    for (const { attributes } of all(doc, 'a[href]')) {
      const target = new URL(attributes.href, new URL(path, base))
      if (target.origin !== base.origin) continue
      const { pathname, hash } = target
      if (shared.some((file) => base.pathname + file === pathname)) continue
      const sameLanguage = path.startsWith('/hyprmac/en/') === pathname.startsWith('/hyprmac/en/')
      const markdown = pathname.endsWith('.md') && pathname.replace(base.pathname, 'dist/')
      if (markdown && sameLanguage && existsSync(markdown)) continue
      if (
        !pages.has(pathname) ||
        (!sameLanguage && !attributes.hreflang) ||
        (hash && !ids.get(pathname)?.has(decodeURIComponent(hash.slice(1))))
      ) {
        errors.push(path + ' → ' + attributes.href)
      }
    }
  }
  assert.deepEqual(errors, [])
})

test('every linked file, picture and script is published', () => {
  const errors = []
  for (const [path, doc] of pages) {
    const nodes = ['link[href]', 'img[src]', 'script[src]'].flatMap((tag) => all(doc, tag))
    for (const { attributes } of nodes) {
      const { origin, pathname } = new URL(attributes.href ?? attributes.src, new URL(path, base))
      if (origin === base.origin && !existsSync(pathname.replace(base.pathname, 'dist/')))
        errors.push(path + ' → ' + pathname)
    }
  }
  assert.deepEqual(errors, [])
})
