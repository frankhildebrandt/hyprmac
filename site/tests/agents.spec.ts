import { expect, test } from '@playwright/test'

test('the Agents page connects the CLI instructions to a usable stdio setup', async ({ page }) => {
  await page.goto('./')
  await page.getByRole('banner').getByRole('link', { name: 'Agents' }).click()
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('HyprMac für Agents')
  const main = page.getByRole('main')
  await expect(main).toContainText('hyprmacctl desktop status')
  await expect(main.getByRole('link', { name: 'agents.json' })).toHaveAttribute(
    'href',
    '/hyprmac/agents.json',
  )
  const config = await page.locator('#mcp pre code').first().textContent()
  expect(JSON.parse(config!).mcpServers.hyprmac).toEqual({
    command: '/Applications/HyprMac/hyprmacctl',
    args: ['mcp'],
  })
  await expect(main).toContainText('tools/list')
})

test('one example can be read as a CLI command or as MCP parameters', async ({ page }) => {
  await page.goto('agents/')
  const examples = page.getByRole('region', { name: 'Befehle ausprobieren' })
  await expect(examples.getByText('hyprmacctl layout set master')).toBeVisible()
  await examples.getByRole('radio', { name: 'MCP' }).check()
  const tool = examples.locator('pre:visible').filter({ hasText: 'layout_set' })
  expect(JSON.parse((await tool.innerText())!)).toEqual({
    name: 'layout_set',
    arguments: { layout: 'master' },
  })
  await expect(examples.getByText('hyprmacctl layout set master')).toBeHidden()
})
