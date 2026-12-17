import { expect, test } from '@playwright/test'

test('narrow screens do not require sideways scrolling', async ({ page }) => {
  for (const width of [320, 390, 768]) {
    await page.setViewportSize({ width, height: 800 })
    for (const path of ['./', 'docs/', 'docs/control/', 'agents/']) {
      await page.goto(path)
      await page.evaluate(() => document.fonts.ready)
      expect(await page.evaluate(() => document.documentElement.scrollWidth), path).toBe(width)
    }
  }
})
