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
  await expect(chapters.getByRole('link')).toHaveCount(globSync('../Docs/*.md').length)
  await chapters.getByRole('link', { name: 'Workspaces und Layouts' }).click()
  await expect(page).toHaveURL(/\/docs\/workspaces\/$/)
  const sections = page.getByRole('navigation', { name: 'Auf dieser Seite' })
  await sections.getByRole('link', { name: 'Direkte Manipulation' }).click()
  await expect(page.locator(':target')).toHaveText('Direkte Manipulation')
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
