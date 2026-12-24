/** What the glass can show: a picture that loads or a card that is painted. */
import { sourceOf } from '../cards/aside.mjs'
import { card } from '../cards/card.mjs'
import { outfits } from '../cards/outfit.mjs'
import { pictures } from '../pictures.mjs'
import { loadTexture } from '../texture.mjs'
import { album, albumOf } from './album.mjs'

/** The addresses of everything that a card needs, as one. */
export const neededBy = card => card.pictures ? albumOf(card.pictures.map(({ file }) => file)) : card.song?.file ?? sourceOf(card)

export function contents(report, load = loadTexture, createCard = card) {
  const slides = pictures(report, album(load)), designs = pictures(report, outfits(report, load)), cards = new Map()
  let wanted
  const picture = () => wanted?.card ? neededBy(wanted.card) : wanted?.source

  /** A picture has no design. The one of the cards stays for the next card. */
  function set(next) {
    wanted = next
    slides.use(picture())
    if (next?.card) designs.use(next.design && JSON.stringify(next.design))
  }

  /** The card of a source lives on while its values change. */
  function painted(time, { image, images } = {}, outfit) {
    if (!cards.has(wanted.source)) cards.set(wanted.source, createCard())
    const shown = cards.get(wanted.source)
    shown.set({ ...wanted, image, images, outfit }, time)
    return { ...wanted, texture: shown.texture, point: shown.area(wanted.focus) ?? wanted.point }
  }

  /** The wanted slide with its texture, or nothing while a picture is loading. */
  function ready(time) {
    const source = picture(), texture = source && slides.get(source)
    if (source && !texture) return undefined
    if (wanted?.card) {
      const design = wanted.design && JSON.stringify(wanted.design), outfit = design && designs.get(design)
      return design && !outfit ? undefined : painted(time, texture, outfit)
    }
    return texture && { ...wanted, texture }
  }

  function draw(time, isShown) {
    slides.release(isShown)
    slides.play(time, Boolean(wanted?.loop))
    for (const [source, shown] of cards) {
      if (source === wanted?.source || isShown(shown.texture)) shown.draw(time)
      else {
        shown.dispose()
        cards.delete(source)
      }
    }
    designs.release(outfit => [...cards.values()].some(shown => shown.outfit === outfit))
  }
  /** What stands out of the slide with this texture. */
  const blocks = texture => [...cards.values()].find(card => card.texture === texture)?.blocks ?? []
  /** Wait until everything has loaded. */
  async function settled() {
    const [isLate] = await Promise.all([slides.settled(), designs.settled()])
    return isLate
  }
  return { set, ready, draw, blocks, settled, postpone: slides.postpone, get isEmpty() { return !wanted } }
}
