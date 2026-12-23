import type { MarkdownInstance } from 'astro'
import { guideSlug, languagePaths } from './links'
import { outline } from './outline'

type Guide = MarkdownInstance<Record<string, unknown>>

export function chapterPaths() {
  const sources = {
    de: import.meta.glob<Guide>('../../Docs/*.md', { eager: true }),
    en: import.meta.glob<Guide>('../docs/en/*.md', { eager: true }),
  }
  const listed = new Set(outline.flatMap(({ chapters }) => Object.keys(chapters)))
  return languagePaths().flatMap(({ params, props: { lang } }) =>
    Object.values(sources[lang]).map((document) => {
      const file = document.file.split('/').pop()!
      if (!listed.has(file)) throw new Error('Missing place in the outline for ' + file)
      const title = document.getHeadings()[0].text
      return {
        params: { ...params, slug: guideSlug(file) },
        props: { lang, document, file, title },
      }
    }),
  )
}
