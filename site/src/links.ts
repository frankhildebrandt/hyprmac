export const home = '/hyprmac/'
export const docs = home + 'docs/'
export const agents = home + 'agents/'
export const repo = 'https://github.com/frankhildebrandt/hyprmac'

export function guideSlug(file: string) {
  const name = file.replace('.md', '')
  if (name === 'GettingStarted') return undefined
  return name.replace(/([a-z])([A-Z])/g, '$1-$2').toLowerCase()
}

export const languages = ['de', 'en'] as const
export type Language = (typeof languages)[number]

export function root(lang: Language) {
  return lang === 'de' ? home : home + 'en/'
}

export function projectLink(url: string, lang: Language = 'de') {
  const [file, hash] = url.split('#')
  const fragment = hash ? '#' + hash : ''
  const toRoot = lang === 'de' ? '../' : '../../../'
  if (file === toRoot + 'README.md') return root(lang) + fragment
  if (file.startsWith(toRoot)) return repo + '/blob/main/' + url.slice(toRoot.length)
  if (!/^[\w-]+\.md$/.test(file)) return url
  const slug = guideSlug(file)
  return root(lang) + 'docs/' + (slug ? slug + '/' : '') + fragment
}

/** Address of the add-on guide as plain Markdown, for agents. */
export function addonGuide(lang: Language) {
  return root(lang) + 'agents/avatar-addons.md'
}

export function languagePaths() {
  return languages.map((lang) => ({
    params: { lang: lang === 'de' ? undefined : lang },
    props: { lang },
  }))
}
