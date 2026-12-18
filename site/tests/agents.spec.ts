import { expect, test } from '@playwright/test'

test('agents can read the command guide without rendering HTML', async ({ request }) => {
  const response = await request.get('agents.json')
  expect(response.ok()).toBe(true)
  expect(response.headers()['content-type']).toContain('application/json')
  const guide = await response.json()
  expect(guide.cli.executable).toBe('hyprmacctl')
  expect(guide.mcp).toMatchObject({ transport: 'stdio', args: ['mcp'], discovery: 'tools/list' })
  expect(guide.examples[0]).toMatchObject({
    readOnly: true,
    cli: ['desktop', 'status'],
    mcp: { name: 'desktop_status', arguments: {} },
  })
  expect(guide.examples).toContainEqual(
    expect.objectContaining({
      readOnly: false,
      cli: ['window', 'set_floating', 'focused', 'true'],
      mcp: { name: 'window_set_floating', arguments: { window: 'focused', floating: true } },
    }),
  )
  expect(guide.instructions.join(' ')).toContain('windows[].atTarget')
})

test('the plain text guide points to HyprBrowser and distinguishes browser actions', async ({
  request,
}) => {
  const text = await (await request.get('llms.txt')).text()
  expect(text).toContain('https://frankhildebrandt.github.io/hyprmac/docs/browser-getting-started/')
  expect(text).toContain('hyprmacctl browser status')
  expect(text).toContain('browser_tab_search')
  expect(text).toContain('(ändert den Browser)')
})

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

test('a plain text guide points an agent at the published endpoints and examples', async ({
  page,
  request,
}) => {
  await page.goto('agents/')
  const link = page.getByRole('link', { name: 'llms.txt' })
  await expect(link).toHaveAttribute('href', '/hyprmac/llms.txt')
  const response = await request.get('llms.txt')
  const text = await response.text()
  expect(text).toContain('https://frankhildebrandt.github.io/hyprmac/agents.json')
  expect(text).toContain('https://frankhildebrandt.github.io/hyprmac/docs/lua/')
  expect(text).toContain('hyprmacctl desktop status')
  expect(text).toContain('tools/list')
  expect(text).toContain('workspace_focus')
  expect(text).toContain('windows[].atTarget')
})
