import { defineConfig } from 'astro/config'
import { satteri } from '@astrojs/markdown-satteri'
import { home, projectLink } from './src/links.ts'

const links = {
  name: 'project-links',
  link(node, ctx) {
    ctx.replaceNode(node, {
      ...node,
      url: projectLink(node.url, ctx.fileURL?.pathname.includes('/site/docs/en/') ? 'en' : 'de'),
    })
  },
}

export default defineConfig({
  site: 'https://frankhildebrandt.github.io',
  base: home,
  markdown: {
    processor: satteri({ mdastPlugins: [links] }),
    shikiConfig: { theme: 'github-dark-default' },
  },
  trailingSlash: 'always',
  devToolbar: { enabled: false },
  // The pictures lie beside the website. Vite otherwise delivers only its own folder.
  vite: { server: { fs: { allow: ['.', '../assets'] } } },
})
