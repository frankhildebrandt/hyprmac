import { expect, test } from '@playwright/test'

test('the navigation links to documentation, Agents and the upstream repository', async ({
  page,
}) => {
  await page.goto('./')
  const nav = page.getByRole('banner')
  await expect(nav.getByRole('link', { name: 'Dokumentation' })).toHaveAttribute(
    'href',
    '/hyprmac/docs/',
  )
  await expect(nav.getByRole('link', { name: 'Agents' })).toHaveAttribute(
    'href',
    '/hyprmac/agents/',
  )
  await expect(nav.getByRole('link', { name: 'GitHub' })).toHaveAttribute(
    'href',
    'https://github.com/frankhildebrandt/hyprmac',
  )
})

test('the landing page offers the setup guide under the GitHub project path', async ({ page }) => {
  await page.goto('./')
  await expect(page.getByRole('link', { name: 'Erste Schritte' })).toHaveAttribute(
    'href',
    '/hyprmac/docs/',
  )
})

test('system protection details stay in the setup guide', async ({ page }) => {
  await page.goto('./')
  expect(await page.getByRole('main').innerText()).not.toMatch(/SIP|Systemintegritätsschutz/)
})

test('the preview explains what each arrangement does', async ({ page }) => {
  await page.goto('./')
  const preview = page.getByRole('region', { name: 'Layoutvorschau' })
  await expect(preview.getByText('Jedes neue Fenster teilt eine Kachel.')).toBeVisible()
  await preview.getByRole('radio', { name: 'Dwindle' }).press('ArrowRight')
  await expect(preview.getByRole('radio', { name: 'Master' })).toBeChecked()
  await expect(preview.getByText('Das Hauptfenster bekommt mehr Platz.')).toBeVisible()
  await page.keyboard.press('ArrowRight')
  await expect(preview.getByRole('radio', { name: 'Floating' })).toBeChecked()
  await expect(preview.getByText('Ein Fenster löst sich aus dem Raster.')).toBeVisible()
})

test('the shortcut tile opens the Lua guide with the demonstrated bindings', async ({ page }) => {
  await page.goto('./')
  const config = page.getByRole('region', { name: 'Lua-Konfiguration' })
  await config.getByRole('link', { name: 'Tastenkürzel einrichten' }).click()
  await expect(page).toHaveURL(/\/hyprmac\/docs\/lua\/$/)
  const article = page.getByRole('article')
  await expect(article).toContainText('~/.config/hyprmac/config.lua')
  await expect(article).toContainText('bind("ctrl+alt+m", "layout.set", "master")')
  await expect(article).toContainText('bind("ctrl+alt+d", "layout.set", "dwindle")')
  await expect(article).toContainText('bind("ctrl+alt+f", "window.set_floating", "focused", true)')
})

test('switching to Master gives the introduction more space and shows its Lua binding', async ({
  page,
}) => {
  await page.goto('./')
  const main = page.getByRole('region', { name: 'HyprMac' })
  await expect(page.getByRole('radio', { name: 'Dwindle' })).toBeChecked()
  await expect(page.getByText('bind("ctrl+alt+d", "layout.set", "dwindle")')).toBeVisible()
  const before = await main.boundingBox()
  await page.getByRole('radio', { name: 'Master' }).check()
  await expect
    .poll(async () => (await main.boundingBox())!.width)
    .toBeGreaterThan(before!.width * 1.1)
  await expect(page.getByText('bind("ctrl+alt+m", "layout.set", "master")')).toBeVisible()
})

test('copying the current shortcut yields just the active Lua binding', async ({
  context,
  page,
}) => {
  await context.grantPermissions(['clipboard-write', 'clipboard-read'])
  await page.goto('./')
  await page.getByRole('radio', { name: 'Floating' }).check()
  await page.getByRole('button', { name: 'Code kopieren' }).click({ timeout: 2500 })
  await expect
    .poll(() => page.evaluate(() => navigator.clipboard.readText()))
    .toBe('bind("ctrl+alt+f", "window.set_floating", "focused", true)')
})

test('the agent window leads directly to the MCP setup', async ({ page }) => {
  await page.goto('./')
  const tile = page.getByRole('region', { name: 'Agents' })
  await expect(tile.getByRole('link', { name: 'Agents einrichten' })).toHaveAttribute(
    'href',
    '/hyprmac/agents/#mcp',
  )
})

test('the preview follows the pointer and returns to rest for reduced motion', async ({ page }) => {
  await page.goto('./')
  const image = page.getByRole('img', { name: 'Hauptfenster' })
  const left = async () => (await image.boundingBox())!.x
  const start = await left()
  await image.hover({ position: { x: 55, y: 120 } })
  await expect.poll(async () => Math.abs((await left()) - start)).toBeGreaterThan(1)
  await page.emulateMedia({ reducedMotion: 'reduce' })
  await expect.poll(left).toBeCloseTo(start, 0)
})

test.describe('mobile without JavaScript', () => {
  test.use({
    javaScriptEnabled: false,
    viewport: { width: 360, height: 800 },
    reducedMotion: 'reduce',
  })

  test('the mountain illustration loads with the static page', async ({ page }) => {
    await page.goto('./')
    const illustration = page.getByRole('img', { name: 'Hauptfenster' })
    expect(
      await illustration.evaluate((image: HTMLImageElement) => image.naturalWidth),
    ).toBeGreaterThan(0)
  })

  test('Floating places the config window on the landscape', async ({ page }) => {
    await page.goto('./')
    await page.getByRole('radio', { name: 'Floating' }).check({ timeout: 2000 })
    const main = await page.getByRole('img', { name: 'Hauptfenster' }).boundingBox()
    const terminal = await page.getByRole('region', { name: 'Lua-Konfiguration' }).boundingBox()
    expect(terminal!.x).toBeLessThan(main!.x + main!.width)
    expect(terminal!.y).toBeLessThan(main!.y + main!.height)
  })

  test('Floating keeps the platform and controls clear of the overlay', async ({ page }) => {
    await page.goto('./')
    await page.evaluate(() => document.fonts.ready)
    const picker = page.getByRole('radio', { name: 'Floating' })
    const position = () => picker.evaluate((input) => input.getBoundingClientRect().y + scrollY)
    const before = await position()
    await picker.check()
    const overlay = await page.getByRole('region', { name: 'Lua-Konfiguration' }).boundingBox()
    const platform = await page.getByText('macOS 26+').boundingBox()
    expect(overlay!.y + overlay!.height).toBeLessThan(platform!.y)
    expect(await position()).toEqual(before)
  })
})

test('the English preview announces a copied shortcut', async ({ context, page }) => {
  await context.grantPermissions(['clipboard-write', 'clipboard-read'])
  await page.goto('en/')
  await page.getByRole('radio', { name: 'Master' }).check()
  const copy = page.getByRole('button', { name: 'Copy code' })
  await copy.click()
  await expect(copy.getByText('Copied')).toBeVisible()
  expect(await page.evaluate(() => navigator.clipboard.readText())).toBe(
    'bind("ctrl+alt+m", "layout.set", "master")',
  )
})

test('all five apps lead to their own build instructions on desktop and mobile', async ({
  page,
}) => {
  for (const width of [320, 1280]) {
    await page.setViewportSize({ width, height: 800 })
    for (const root of ['./', 'en/']) {
      for (const name of ['HyprMac', 'HyprBrowser', 'HyprTerm', 'HyprVoice', 'HyprAvatar']) {
        await page.goto(root)
        const link = page.locator('main nav.apps').getByRole('link', { name: new RegExp(name) })
        await expect(link).toBeInViewport()
        await expect
          .poll(() => link.locator('img').evaluate((img: HTMLImageElement) => img.naturalWidth))
          .toBe(256)
        await link.click()
        await expect(page.locator('h2:target')).toBeInViewport()
        await expect(page.getByRole('heading', { level: 1 })).toContainText(name)
      }
    }
  }
})

test('the command line tools lead to their guides on desktop and mobile', async ({ page }) => {
  for (const width of [320, 1280]) {
    await page.setViewportSize({ width, height: 800 })
    for (const [root, name] of [
      ['./', 'CLI-Tools'],
      ['en/', 'CLI tools'],
    ]) {
      await page.goto(root)
      const tools = page.getByRole('navigation', { name, exact: true })
      await expect(tools.getByRole('link')).toHaveCount(2)
      await expect(page.locator('main > :last-child')).toHaveAccessibleName(name)
      await tools.getByRole('link', { name: /hyprmacctl/ }).click()
      await expect(page).toHaveURL(new RegExp('/docs/control/$'))
      await page.goBack()
      await tools.getByRole('link', { name: /HyprKeepr/ }).click()
      await expect(page).toHaveURL(new RegExp('/docs/hypr-keepr/$'))
    }
  }
})
