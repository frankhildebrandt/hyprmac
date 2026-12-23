/** Loads what a design needs: its fonts and its logo. Something that is missing is reported, and the talk goes on without it. */
import { loadTexture } from '../texture.mjs'
import { hologram, paletteOf } from './palette.mjs'

/** Every file is one font family, so that two versions of a design never mix. */
async function loadFont(url, weight, family) {
  const face = new FontFace(family, `url("${url}")`, { weight })
  document.fonts.add(await face.load())
}

/** A name of the system, or the files of the design. A bold one of its own serves titles. */
async function typefaceOf({ font, boldFont }, load) {
  const family = `design ${font ?? ''} ${boldFont ?? ''}`, isFile = font?.startsWith('/')
  if (isFile) await load(font, boldFont ? '100 599' : '100 900', family)
  if (boldFont) await load(boldFont, isFile ? '600 900' : '100 900', family)
  return [isFile || boldFont ? family : undefined, isFile ? undefined : font].filter(Boolean).map(name => JSON.stringify(name)).concat(hologram.typeface).join(', ')
}

/** The design travels as text, because an outfit is found again by its name. */
export const outfits = (report, load = loadTexture, addFont = loadFont) => async text => {
  const design = JSON.parse(text)
  const attempt = async (source, work) => {
    try { return await work() } catch (error) { report(source, error) }
  }
  const [picture, typeface] = await Promise.all([
    design.logo && attempt(design.logo, () => load(design.logo, () => {})),
    attempt(design.font ?? design.boldFont, () => typefaceOf(design, addFont)),
  ])
  return { ...paletteOf(design), logo: picture?.image, footer: design.footer, ...typeface && { typeface }, dispose: () => picture?.dispose() }
}
