export const home = '/hyprmac/'
export const docs = home + 'docs/'
export const agents = home + 'agents/'
export const repo = 'https://github.com/frankhildebrandt/hyprmac'

export function guideSlug(file: string) {
  const name = file.replace('.md', '')
  if (name === 'GettingStarted') return undefined
  return name.replace(/([a-z])([A-Z])/g, '$1-$2').toLowerCase()
}

export function projectLink(url: string) {
  const [file, hash] = url.split('#')
  const fragment = hash ? '#' + hash : ''
  if (file === '../README.md') return home + fragment
  if (file.startsWith('../')) return repo + '/blob/main/' + url.slice(3)
  if (!/^[\w-]+\.md$/.test(file)) return url
  const slug = guideSlug(file)
  return docs + (slug ? slug + '/' : '') + fragment
}
