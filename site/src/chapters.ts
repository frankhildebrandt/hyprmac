import type { MarkdownInstance } from 'astro'
import { guideSlug, projectLink, languagePaths } from './links'

type Guide = MarkdownInstance<Record<string, unknown>>

export function chapterPaths() {
  const sources = {
    de: import.meta.glob<Guide>('../../Docs/*.md', { eager: true }),
    en: import.meta.glob<Guide>('../docs/en/*.md', { eager: true }),
  }
  return languagePaths().flatMap(({ params, props: { lang } }) => {
    const chapters = Object.values(sources[lang]).map((document) => {
      const file = document.file.split('/').pop()!
      const title = document.getHeadings()[0].text
      return { document, file, title, href: projectLink(file, lang) }
    })
    const priority = [
      'GettingStarted.md',
      'Lua.md',
      'Workspaces.md',
      'BrowserGettingStarted.md',
      'BrowserInteraction.md',
      'HyprBrowser.md',
      'HyprTerm.md',
      'HyprTermShaders.md',
      'HyprVoice.md',
      'HyprAvatar.md',
      'AvatarTalks.md',
      'AvatarAddons.md',
      'HyprKeepr.md',
      'Control.md',
      'Architecture.md',
    ]
    const order = (file: string) =>
      priority.includes(file) ? priority.indexOf(file) : priority.length
    chapters.sort((a, b) => order(a.file) - order(b.file))
    const links = chapters.map(({ href, title }) => ({ href, text: title }))
    return chapters.map(({ document, file, title }) => ({
      params: { ...params, slug: guideSlug(file) },
      props: { lang, document, file, title, links },
    }))
  })
}
