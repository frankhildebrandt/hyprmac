import { defineConfig } from 'astro/config'
import { satteri } from '@astrojs/markdown-satteri'
import { home, projectLink } from './src/links.ts'

const links = {
  name: 'project-links',
  link(node, ctx) {
    ctx.replaceNode(node, { ...node, url: projectLink(node.url) })
  },
}

export default defineConfig({
  site: 'https://frankhildebrandt.github.io',
  base: home,
  markdown: { processor: satteri({ mdastPlugins: [links] }) },
  trailingSlash: 'always',
  devToolbar: { enabled: false },
})
