/** Slides as pages of a document. Everything on a page has arrived and nothing moves. */
import { card } from '../cards/card.mjs'
import { background } from '../cards/face.mjs'
import { height, width } from '../cards/style.mjs'
import { album } from '../display/album.mjs'
import { neededBy } from '../display/content.mjs'
import { loadTexture } from '../texture.mjs'
import { listen } from './words.mjs'

/** Pages are read from nearby and printed, so they have more points than the display. */
const density = 2, quality = .92
/** By now everything has settled. */
const atRest = 1000
const sheet = () => Object.assign(document.createElement('canvas'), { width: width * density, height: height * density })

/** The whole picture in the middle of the page. */
function fitted(context, image) {
  const scale = Math.min(width / image.width, height / image.height), wide = image.width * scale, high = image.height * scale
  background(context)
  context.drawImage(image, (width - wide) / 2, (height - high) / 2, wide, high)
}

export const pages = (load = album(loadTexture), createCanvas = sheet) => async ({ source, card: content }) => {
  const canvas = createCanvas(), context = canvas.getContext('2d')
  const needed = content ? neededBy(content) : source, loaded = needed && await load(needed, () => {})
  const words = listen({ context, width: canvas.width, height: canvas.height })
  context.scale(density, density)
  if (content) {
    const painted = card(() => canvas)
    painted.set({ card: content, image: loaded?.image, images: loaded?.images }, 0)
    painted.draw(atRest)
  } else fitted(context, loaded.image)
  const picture = canvas.toDataURL('image/jpeg', quality)
  loaded?.dispose()
  return { picture, words }
}
