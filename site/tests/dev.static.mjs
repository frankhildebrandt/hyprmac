import { test } from 'node:test'
import assert from 'node:assert/strict'
import { dev } from 'astro'
import { parse } from 'ultrahtml'
import { querySelectorAll as all } from 'ultrahtml/selector'

test('the development server delivers every picture of the homepage', async () => {
  const server = await dev({ logLevel: 'silent', server: { host: '127.0.0.1', port: 4339 } })
  try {
    const home = `http://127.0.0.1:${server.address.port}/hyprmac/`
    const pictures = all(parse(await (await fetch(home)).text()), 'img')
    assert.ok(pictures.length > 5)
    for (const { attributes } of pictures) {
      const url = new URL(attributes.src.replace(/&(amp|#38);/g, '&'), home)
      const response = await fetch(url)
      assert.equal(response.status, 200, attributes.src)
      assert.match(response.headers.get('content-type'), /^image\//)
    }
  } finally {
    await server.stop()
  }
})
