import { test, expect } from '@playwright/test'
import axe from 'axe-core'

declare global {
  interface Window {
    axe: typeof axe
  }
}

const routes = [
  '',
  'docs/',
  'docs/lua/',
  'docs/hypr-voice/',
  'docs/hypr-avatar/',
  'docs/avatar-talks/',
  'agents/',
]
for (const path of routes.flatMap((route) => ['./' + route, 'en/' + route])) {
  test('accessible structure and contrast on ' + path, async ({ page }) => {
    await page.goto(path)
    await page.addScriptTag({ content: axe.source })
    const violations = await page.evaluate(async () => {
      const results = await window.axe.run({
        runOnly: { type: 'tag', values: ['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa'] },
      })
      return results.violations.map(({ id, nodes }) => ({
        id,
        elements: nodes.slice(0, 4).map((n) => [n.target, n.failureSummary]),
      }))
    })
    expect(violations).toEqual([])
  })
}
