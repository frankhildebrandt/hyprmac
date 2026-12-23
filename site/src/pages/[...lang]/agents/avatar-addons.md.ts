import type { APIRoute } from 'astro'
import de from '../../../../../Docs/AvatarAddons.md?raw'
import en from '../../../../docs/en/AvatarAddons.md?raw'
import { languagePaths, projectLink, type Language } from '../../../links'

const guides = { de, en }

export function getStaticPaths() {
  return languagePaths()
}

/** The add-on guide without the website around it. Relative links become absolute. */
export const GET: APIRoute = ({ props, site }) => {
  const lang = props.lang as Language
  const markdown = guides[lang].replace(
    /\]\(([^)]+)\)/g,
    (_, url: string) => '](' + new URL(projectLink(url, lang), site) + ')',
  )
  return new Response(markdown)
}
