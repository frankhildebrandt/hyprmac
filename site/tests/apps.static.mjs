import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { parse, renderSync } from 'ultrahtml'
import { querySelector as find, querySelectorAll as all } from 'ultrahtml/selector'

const page = (path) => parse(readFileSync('dist/' + path + 'index.html', 'utf8'))
const apps = [
  ['HyprMac', 'icon', 'docs/', 'bauen-und-starten', 'build-and-launch'],
  [
    'HyprBrowser',
    'browser',
    'docs/browser-getting-started/',
    'installierte-app-oder-eigener-build',
    'installed-app-or-local-build',
  ],
  ['HyprTerm', 'terminal', 'docs/hypr-term/', 'bauen-und-starten', 'build-and-launch'],
  ['HyprVoice', 'voice', 'docs/hypr-voice/', 'bauen-und-starten', 'build-and-launch'],
]

test('both homepages show the original icons and each app’s own local build guide', () => {
  for (const root of ['', 'en/']) {
    const home = page(root)
    const links = all(find(home, 'main'), 'nav.apps a')
    assert.equal(links.length, apps.length)
    for (const [i, [name, icon, path, de, en]] of apps.entries()) {
      const link = links[i]
      assert.equal(find(link, 'strong').children[0].value, name)
      assert.match(renderSync(link), root ? /Build separately/ : /Separat bauen/)
      assert.equal(link.attributes.href, '/hyprmac/' + root + path + '#' + (root ? en : de))
      const src = find(link, 'img').attributes.src
      assert.deepEqual(
        readFileSync(src.replace('/hyprmac/', 'dist/')),
        readFileSync('../assets/' + icon + '.png'),
      )
      assert.ok(find(home, 'meta[name="description"]').attributes.content.includes(name))
    }
    assert.match(renderSync(links[2]), /[Pp]rototyp/)
  }
})

test('each setup chapter carries its app icon, a build command and links to the other apps', () => {
  for (const root of ['', 'en/']) {
    for (const [name, icon, path, de, en] of apps) {
      const guide = page(root + path)
      assert.ok(find(guide, 'h2[id="' + (root ? en : de) + '"]'), name)
      const article = find(guide, 'article')
      const image = find(article, 'img').attributes.src
      assert.deepEqual(
        readFileSync(image.replace('/hyprmac/', 'dist/')),
        readFileSync('../assets/' + icon + '.png'),
      )
      assert.equal(find(guide, 'link[rel="icon"]').attributes.href, image)
      assert.equal(
        new URL(find(guide, 'meta[property="og:image"]').attributes.content).pathname,
        image,
      )
      const commands = all(article, 'pre')
        .map((block) => renderSync(block).replace(/<[^>]+>/g, ''))
        .join('\n')
      assert.ok(
        commands.includes(
          name === 'HyprTerm' ? 'bash ../GhosttyMetal/prepare.sh' : 'bash scripts/build.sh',
        ),
        name,
      )
      for (const [other, , route] of apps) {
        if (other !== name)
          assert.ok(find(article, 'a[href="/hyprmac/' + root + route + '"]'), other)
      }
    }
  }
})

test('the agent guides show a read-only command for each standalone app', () => {
  const plain = readFileSync('dist/llms.txt', 'utf8')
  for (const root of ['', 'en/']) {
    const cli = find(page(root + 'agents/'), '#cli')
    for (const [i, [name, , path]] of apps.entries()) {
      const command =
        'hyprmacctl ' +
        ['desktop status', 'browser status', 'terminal session list', 'voice status'][i]
      const text = renderSync(cli).replace(/<[^>]+>/g, '')
      assert.ok(text.includes(name) && text.includes(command), command)
      assert.ok(
        all(cli, 'a').some((a) => a.attributes.href.split('#')[0] === '/hyprmac/' + root + path),
      )
      assert.ok(plain.includes(command) && plain.includes('/hyprmac/' + path), name)
    }
  }
})
