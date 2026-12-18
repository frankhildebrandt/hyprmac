import { expect, test } from '@playwright/test'
import { globSync } from 'node:fs'

test('all pages, assets and fragment links resolve under the GitHub project path', async ({
  page,
  baseURL,
}) => {
  const files = globSync('**/*', { cwd: 'dist' })
  const paths = new Set(
    files.map((file) => new URL(file.replace(/index\.html$/, ''), baseURL).pathname),
  )
  const ids = new Map<string, Set<string>>()
  const links = new Set<string>()
  for (const file of files.filter((file) => file.endsWith('index.html'))) {
    const url = new URL(file.replace(/index\.html$/, ''), baseURL)
    const result = await page.goto(url.href)
    expect(result?.ok(), file).toBe(true)
    ids.set(
      url.pathname,
      new Set(await page.locator('[id]').evaluateAll((nodes) => nodes.map((node) => node.id))),
    )
    const references = await page
      .locator('a[href],link[href],img[src],script[src]')
      .evaluateAll((nodes) =>
        nodes.map((node) => node.getAttribute('href') ?? node.getAttribute('src')!),
      )
    for (const reference of references) {
      const target = new URL(reference, url)
      if (target.origin === url.origin) links.add(target.href)
    }
  }
  for (const link of links) {
    const { pathname, hash } = new URL(link)
    expect.soft(paths.has(pathname), link).toBe(true)
    if (hash)
      expect.soft(ids.get(pathname)?.has(decodeURIComponent(hash.slice(1))), link).toBe(true)
  }
})

test('credits include the licenses of the locally served artwork code and fonts', async ({
  page,
}) => {
  await page.goto('./')
  await page.getByRole('link', { name: 'Lizenzen' }).click({ timeout: 2000 })
  const licenses = await page.locator('body').innerText()
  for (const name of ['slop3.js', 'Geist', 'Geist Mono', 'Unbounded'])
    expect(licenses).toContain(name)
  expect(licenses).toContain('Permission is hereby granted')
  expect(licenses).toContain('SIL OPEN FONT LICENSE')
})
