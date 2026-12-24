/** Loads what a design needs: its fonts and its logo. Something that is missing is reported, and the talk goes on without it. */
import { loadTexture } from '../texture.mjs'
import { hologram, paletteOf } from './palette.mjs'

/** Every file is a font family of its own, so that two versions of a design never mix. Returns a function that removes it again. */
async function loadFont(url, family) {
  const face = new FontFace(family, `url("${url}")`, { weight: '100 900' })
  document.fonts.add(await face.load())
  return () => document.fonts.delete(face)
}

const isFile = font => font?.startsWith('/')
const familyOf = font => isFile(font) ? `design ${font}` : font
/** The first of these fonts that has a letter draws it. */
const typefaceOf = fonts => [...fonts.filter(Boolean).map(font => JSON.stringify(familyOf(font))), hologram.typeface].join(', ')

/** The design travels as text, because an outfit is found again by its name. */
export const outfits = (report, load = loadTexture, addFont = loadFont) => async text => {
  const design = JSON.parse(text), { logo, font, boldFont, footer } = design
  const attempt = async (source, work) => {
    try { return await work() } catch (error) { report(source, error) }
  }
  const [picture, ...fonts] = await Promise.all([
    logo && attempt(logo, () => load(logo, () => {})),
    ...[font, boldFont].filter(isFile).map(file => attempt(file, () => addFont(file, familyOf(file)))),
  ])
  function dispose() {
    picture?.dispose()
    for (const letGo of fonts) letGo?.()
  }
  return { ...paletteOf(design), logo: picture?.image, footer, typeface: typefaceOf([font]), boldface: typefaceOf([boldFont, font]), dispose }
}

/** The same for a document or a film, where a file that is missing is an error. */
export const completeOutfits = load => outfits((source, error) => { throw new Error(`${source}: ${error.message ?? 'cannot be loaded'}`) }, load)
