import { expect, test } from '@playwright/test'

test('narrow screens do not require sideways scrolling', async ({ page }) => {
  for (const width of [320, 390, 768]) {
    await page.setViewportSize({ width, height: 800 })
    const routes = [
      '',
      'docs/',
      'docs/lua/',
      'docs/control/',
      'docs/browser-getting-started/',
      'docs/hypr-term/',
      'docs/hypr-voice/',
      'docs/hypr-avatar/',
      'docs/avatar-talks/',
      'agents/',
    ]
    for (const path of routes.flatMap((route) => ['./' + route, 'en/' + route])) {
      await page.goto(path)
      await page.evaluate(() => document.fonts.ready)
      expect(await page.evaluate(() => document.documentElement.scrollWidth), path).toBe(width)
    }
  }
})

test('command names in the Lua reference stay in one piece on a phone', async ({ page }) => {
  await page.setViewportSize({ width: 320, height: 800 })
  await page.goto('docs/lua/')
  await page.evaluate(() => document.fonts.ready)
  const name = page.getByText('"app.screen_permissions"', { exact: true })
  expect(await name.evaluate((node) => node.getClientRects().length)).toBe(1)
})

test('mobile readers can see each Lua example without scrolling inside the code block', async ({
  page,
}) => {
  await page.setViewportSize({ width: 320, height: 800 })
  await page.goto('docs/lua/')
  await page.evaluate(() => document.fonts.ready)
  const examples = page.getByRole('article').locator('pre')
  await expect(examples.first()).toBeVisible()
  expect(
    await examples.evaluateAll((blocks) => blocks.every((b) => b.scrollWidth <= b.clientWidth)),
  ).toBe(true)
})
