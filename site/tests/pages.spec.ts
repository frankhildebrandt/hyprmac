import { expect, test } from '@playwright/test'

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
