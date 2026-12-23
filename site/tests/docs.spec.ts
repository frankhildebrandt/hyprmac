import { test, expect } from '@playwright/test'
import { globSync } from 'node:fs'

test('first steps explains system protection and how to build HyprMac', async ({ page }) => {
  await page.goto('./')
  await page.getByRole('link', { name: 'Erste Schritte' }).click()
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('HyprMac ausprobieren')
  const guide = page.getByRole('article')
  await expect(guide).toContainText('System Integrity Protection, kurz SIP')
  await expect(guide).toContainText('schützt wichtige Systemdateien')
  await expect(guide).toContainText('bash scripts/build.sh')
})

test('Markdown links take readers to the right section or source file', async ({ page }) => {
  await page.goto('docs/')
  const article = page.getByRole('article')
  await expect(article.getByRole('link', { name: 'Standardkonfiguration' })).toHaveAttribute(
    'href',
    'https://github.com/frankhildebrandt/hyprmac/blob/main/Examples/config.lua',
  )
  await article.getByRole('link', { name: 'Ziele', exact: true }).click()
  await expect(page).toHaveURL(/\/hyprmac\/docs\/control\/#workspace-navigation$/)
  await expect(page.locator(':target')).toHaveText('Workspace-Navigation')
})

test('reading a chapter provides both chapter and section navigation', async ({ page }) => {
  await page.goto('docs/')
  const chapters = page.getByRole('navigation', { name: 'Dokumentation' })
  await expect(chapters.locator('a')).toHaveCount(globSync('../Docs/*.md').length)
  await chapters.getByRole('link', { name: 'Workspaces und Layouts' }).click()
  await expect(page).toHaveURL(/\/docs\/workspaces\/$/)
  const sections = page.getByRole('navigation', { name: 'Auf dieser Seite' })
  await sections.getByRole('link', { name: 'Direkte Manipulation' }).click()
  await expect(page.locator(':target')).toHaveText('Direkte Manipulation')
})

test('chapters are grouped by app and only the group of the open chapter is unfolded', async ({
  page,
}) => {
  await page.goto('docs/')
  const chapters = page.getByRole('navigation', { name: 'Dokumentation' })
  const visible = chapters.locator('.group a:visible')
  await expect(visible).toHaveText([
    'Erste Schritte',
    'Lua-Konfiguration',
    'Workspaces und Layouts',
    'HyprVoice',
  ])
  await chapters.getByText('HyprBrowser', { exact: true }).click()
  await chapters.getByRole('link', { name: 'Bedienung' }).click()
  await expect(page).toHaveURL(/\/docs\/browser-interaction\/$/)
  await expect(chapters.getByRole('link', { name: 'Bedienung' })).toHaveAttribute(
    'aria-current',
    'page',
  )
  await expect(visible).toHaveText([
    'Erste Schritte',
    'Bedienung',
    'T3 Code',
    'Aufbau',
    'HyprVoice',
  ])
})

test('the command line tools share one group', async ({ page }) => {
  await page.goto('docs/hypr-keepr/')
  const group = page.locator('.group', { hasText: 'CLI-Tools' })
  await expect(group.locator('a:visible')).toHaveText(['hyprmacctl und MCP', 'HyprKeepr'])
  await expect(group.getByRole('link', { name: 'HyprKeepr' })).toHaveAttribute(
    'aria-current',
    'page',
  )
})

test('tests and releases have their own chapter apart from first steps', async ({ page }) => {
  await page.goto('docs/')
  await expect(page.getByRole('heading', { name: 'Prüfen' })).toHaveCount(0)
  await page.locator('.prose').getByRole('link', { name: 'Entwicklung' }).click()
  await expect(page).toHaveURL(/\/docs\/development\/$/)
  for (const name of ['Prüfen', 'Gemeinsame DMG erstellen']) {
    await expect(page.getByRole('heading', { name, level: 2 })).toBeVisible()
  }
  const group = page.locator('.group', { hasText: 'Technik' })
  await expect(group.locator('a[aria-current="page"]')).toHaveText('Entwicklung')
})

test('the outline nests subsections and follows the reader', async ({ page }) => {
  await page.goto('docs/hypr-avatar/')
  const sections = page.getByRole('navigation', { name: 'Auf dieser Seite' })
  await expect(sections.locator('li li').getByRole('link', { name: 'Holodeck' })).toBeVisible()
  const current = sections.locator('[aria-current]')
  await expect(current).toHaveCount(0)
  for (const name of ['Holodeck', 'Effekte', 'Bauen und starten']) {
    await page
      .getByRole('article')
      .getByRole('heading', { name, exact: true })
      .evaluate((heading) => heading.scrollIntoView())
    await expect(current).toHaveText(name)
  }
  await page.evaluate(() => scrollTo(0, document.body.scrollHeight))
  await expect(current).toHaveText('Noch offen')
})

test('the Lua guide follows setup and offers a direct route to troubleshooting', async ({
  page,
}) => {
  await page.goto('docs/')
  const chapters = page.getByRole('navigation', { name: 'Dokumentation' })
  const lua = chapters.getByRole('link').nth(1)
  await expect(lua).toHaveText('Lua-Konfiguration')
  await lua.click()
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Lua-Konfiguration')
  const sections = page.getByRole('navigation', { name: 'Auf dieser Seite' })
  await sections.getByRole('link', { name: 'Fehler finden' }).click()
  await expect(page.locator(':target')).toHaveText('Fehler finden')
  await expect(page.getByRole('article')).toContainText('configError')
})

test('a command block copies only the command text', async ({ context, page }) => {
  await context.grantPermissions(['clipboard-write', 'clipboard-read'])
  await page.goto('docs/')
  await page
    .getByRole('article')
    .getByRole('button', { name: 'Code kopieren' })
    .first()
    .click({ timeout: 2000 })
  await expect
    .poll(() => page.evaluate(() => navigator.clipboard.readText()))
    .toBe('git clone https://github.com/frankhildebrandt/hyprmac.git\ncd hyprmac')
})

test.describe('without JavaScript', () => {
  test.use({ javaScriptEnabled: false })
  test('the language switch keeps the chapter', async ({ page }) => {
    await page.goto('docs/architecture/')
    const english = page.getByRole('link', { name: 'English', exact: true })
    await english.focus()
    await page.keyboard.press('Enter')
    await expect(page).toHaveURL(/\/hyprmac\/en\/docs\/architecture\/$/)
    await expect(page.locator('html')).toHaveAttribute('lang', 'en')
    await page.getByRole('link', { name: 'Deutsch', exact: true }).click()
    await expect(page).toHaveURL(/\/hyprmac\/docs\/architecture\/$/)
    await expect(page.getByRole('heading', { level: 1 })).toHaveText('Systemaufbau')
  })
})
