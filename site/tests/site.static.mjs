import { test } from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { readFileSync } from 'node:fs'
import { parse, renderSync } from 'ultrahtml'
import { querySelector as find, querySelectorAll as all } from 'ultrahtml/selector'

const page = (path) => parse(readFileSync('dist/' + path + 'index.html', 'utf8'))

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
  assert.equal(find(doc, 'title').children[0].value, 'Try HyprMac · HyprMac documentation')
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

test('the English agent guide links to the shared machine formats and English setup', () => {
  const doc = page('en/agents/')
  assert.equal(find(doc, 'h1').children[0].value, 'HyprMac for agents')
  assert.ok(find(doc, 'a[href="/hyprmac/agents.json"]'))
  assert.ok(find(doc, 'a[href="/hyprmac/llms.txt"]'))
  assert.ok(find(doc, 'a[href="/hyprmac/en/docs/#build-and-launch"]'))
  assert.ok(find(doc, 'a[href="/hyprmac/en/docs/browser-getting-started/"]'))
})

test('all examples keep the shared CLI and MCP payloads while translating their effects and titles', () => {
  const de = page('agents/')
  const en = page('en/agents/')
  const guide = JSON.parse(readFileSync('src/agents.json', 'utf8'))
  const titles = all(en, 'h3')
  const rows = all(en, '.example')
  assert.equal(titles.length, guide.examples.length)
  assert.equal(titles[0].children[0].value, 'Read desktop status')
  for (const [index, example] of guide.examples.entries()) {
    assert.ok(titles[index].children[0].value)
    assert.notEqual(titles[index].children[0].value, example.title)
    const targets = { browser: 'changes the browser', avatar: 'changes the stage' }
    const change = targets[example.cli[0]] ?? 'changes the desktop'
    const effect = example.readOnly ? 'read only' : change
    assert.equal(find(rows[index], 'span').children[0].value, effect)
  }
  const commands = (doc) => all(doc, 'pre').map(renderSync)
  assert.deepEqual(commands(en), commands(de))
  assert.equal(all(en, '.example pre').length, 2 * guide.examples.length)
  const floating = guide.examples.find(({ mcp }) => mcp.name === 'window_set_floating')
  assert.equal(floating.readOnly, false)
})

test('a copied example reaches the CLI with its arguments unchanged', () => {
  const { examples } = JSON.parse(readFileSync('src/agents.json', 'utf8'))
  const commands = readFileSync('dist/llms.txt', 'utf8').match(/(?<=^- CLI `).*(?=`$)/gm)
  const shown = all(page('agents/'), '.example').map((row) =>
    renderSync(find(find(row, '.cli'), 'pre'))
      .replace(/<[^>]+>/g, '')
      .replace(/&#(x?)([\da-f]+);/gi, (_, hex, code) =>
        String.fromCodePoint(parseInt(code, hex ? 16 : 10)),
      )
      .replaceAll('&quot;', '"')
      .replaceAll('&lt;', '<')
      .replaceAll('&amp;', '&'),
  )
  const read = (command) =>
    execFileSync('sh', ['-c', command.replace('hyprmacctl', "printf '%s\\n'")], {
      encoding: 'utf8',
    })
  for (const list of [commands, shown]) {
    assert.equal(list.length, examples.length)
    for (const [index, { cli }] of examples.entries())
      assert.equal(read(list[index]), cli.join('\n') + '\n')
  }
})

test('agents find the add-on guide from every entry point and read it as Markdown', () => {
  const file = 'agents/avatar-addons.md'
  for (const [lang, heading] of [
    ['', '# Add-ons für HyprAvatar bauen'],
    ['en/', '# Build add-ons for HyprAvatar'],
  ]) {
    const markdown = readFileSync('dist/' + lang + file, 'utf8')
    assert.ok(markdown.startsWith(heading))
    assert.match(markdown, /"id": "lucky-wheel"/)
    assert.doesNotMatch(markdown, /\]\((?!https:)/, 'every link works outside the website')
    const doc = page(lang + 'agents/')
    assert.ok(find(doc, 'a[href="/hyprmac/' + lang + file + '"]'))
    assert.ok(find(doc, 'a[href="/hyprmac/' + lang + 'docs/avatar-addons/"]'))
  }
  const url = 'https://frankhildebrandt.github.io/hyprmac/' + file
  assert.ok(readFileSync('dist/llms.txt', 'utf8').includes(url))
  const { guides } = JSON.parse(readFileSync('dist/agents.json', 'utf8'))
  assert.equal(guides[0].markdown.de, url)
  assert.equal(guides[0].markdown.en, url.replace('hyprmac/', 'hyprmac/en/'))
})
