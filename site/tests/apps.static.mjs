import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { parse, renderSync } from 'ultrahtml'
import { querySelector as find, querySelectorAll as all } from 'ultrahtml/selector'

const page = (path) => parse(readFileSync('dist/' + path + 'index.html', 'utf8'))
const build = ['bauen-und-starten', 'build-and-launch']
const apps = [
  ['HyprMac', 'icon', 'docs/', 'desktop status', ...build],
  [
    'HyprBrowser',
    'browser',
    'docs/browser-getting-started/',
    'browser status',
    'installierte-app-oder-eigener-build',
    'installed-app-or-local-build',
  ],
  ['HyprTerm', 'terminal', 'docs/hypr-term/', 'terminal session list', ...build],
  ['HyprVoice', 'voice', 'docs/hypr-voice/', 'voice status', ...build],
  ['HyprAvatar', 'avatar', 'docs/hypr-avatar/', 'avatar status', ...build],
]
const inDiskImage = apps.filter(([name]) => name !== 'HyprAvatar')

test('both homepages show the original icons and each app’s own local build guide', () => {
  for (const root of ['', 'en/']) {
    const home = page(root)
    const links = all(find(home, 'main'), 'nav.apps a')
    assert.equal(links.length, apps.length)
    for (const [i, [name, icon, path, , de, en]] of apps.entries()) {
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
  }
})

test('each setup chapter carries its app icon, a build command and links to the other apps', () => {
  for (const root of ['', 'en/']) {
    for (const [name, icon, path, , de, en] of apps) {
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
    for (const [name, , path, status] of apps) {
      const command = 'hyprmacctl ' + status
      const text = renderSync(cli).replace(/<[^>]+>/g, '')
      assert.ok(text.includes(name) && text.includes(command), command)
      assert.ok(
        all(cli, 'a').some((a) => a.attributes.href.split('#')[0] === '/hyprmac/' + root + path),
      )
      assert.ok(plain.includes(command) && plain.includes('/hyprmac/' + path), name)
    }
  }
  for (const text of [
    'https://frankhildebrandt.github.io/hyprmac/agents.json',
    'https://frankhildebrandt.github.io/hyprmac/docs/lua/',
    '(ändert den Browser)',
    '"name":"browser_tab_search"',
  ])
    assert.ok(plain.includes(text), text)
})

const releases = 'https://github.com/frankhildebrandt/hyprmac/releases'

test('all four setup guides link to the latest shared disk image release in both languages', () => {
  for (const root of ['', 'en/']) {
    for (const [, , route] of inDiskImage) {
      const link = find(page(root + route), `main a[href="${releases}/latest"]`)
      assert.ok(link, root + route)
      assert.match(renderSync(link), /DMG/)
    }
  }
})

test('both homepages show what HyprAvatar does and that it needs its own build', () => {
  for (const [root, anchors, build] of [
    [
      '',
      [
        'avatar-talks/#vorträge',
        'hypr-avatar/#hinweise',
        'avatar-talks/#film',
        'hypr-avatar/#add-ons',
      ],
      'bauen-und-starten',
    ],
    [
      'en/',
      ['avatar-talks/#talks', 'hypr-avatar/#notices', 'avatar-talks/#film', 'hypr-avatar/#add-ons'],
      'build-and-launch',
    ],
  ]) {
    const show = find(page(root), 'main section.show')
    assert.ok(show, root || 'de')
    assert.match(find(show, 'img').attributes.alt, /Axo/)
    const docs = '/hyprmac/' + root + 'docs/'
    assert.deepEqual(
      all(show, 'li a').map((link) => decodeURI(link.attributes.href)),
      anchors.map((anchor) => docs + anchor),
    )
    assert.equal(find(show, 'a.own-build').attributes.href, docs + 'hypr-avatar/#' + build)
    assert.match(renderSync(show), root ? /not in the DMG yet/ : /noch nicht in der DMG/)
  }
})

test('every chapter about HyprAvatar carries its icon', () => {
  for (const root of ['', 'en/'])
    for (const chapter of ['hypr-avatar', 'avatar-talks', 'avatar-addons']) {
      const icon = find(page(root + 'docs/' + chapter + '/'), 'link[rel="icon"]').attributes.href
      assert.deepEqual(
        readFileSync(icon.replace('/hyprmac/', 'dist/')),
        readFileSync('../assets/avatar.png'),
        root + chapter,
      )
    }
})

test('the DMG and its checksum link both target the advertised version on each homepage', () => {
  for (const root of ['', 'en/']) {
    const hero = find(page(root), 'main .stage')
    const download = find(hero, 'a[href$=".dmg"]')
    assert.ok(download, root || 'de')
    assert.match(renderSync(download), root ? /Download DMG/ : /DMG laden/)
    const details = find(hero, '.platform a')
    const [, version] = renderSync(details).match(/>\s*v(\d+\.\d+\.\d+)\b/)
    assert.equal(details.attributes.href, `${releases}/tag/v${version}`)
    assert.match(details.attributes['aria-label'], root ? /checksum/ : /Prüfsumme/)
    assert.equal(
      download.attributes.href,
      `${releases}/download/v${version}/HyprMac-${version}-arm64.dmg`,
    )
  }
})
