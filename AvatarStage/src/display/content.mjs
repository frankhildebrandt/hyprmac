/** What the glass can show: a picture that loads or a card that is painted. */
import { sourceOf } from '../cards/aside.mjs'
import { card } from '../cards/card.mjs'
import { pictures } from '../pictures.mjs'

export function contents(report, load, createCard = card) {
  const slides = pictures(report, load), cards = new Map()
  let wanted
  const picture = () => wanted?.card ? sourceOf(wanted.card) : wanted?.source

  function set(next) {
    wanted = next
    slides.use(picture())
  }

  /** The card of a source lives on while its values change. */
  function painted(time, image) {
    if (!cards.has(wanted.source)) cards.set(wanted.source, createCard())
    const shown = cards.get(wanted.source)
    shown.set({ ...wanted, image }, time)
    return { ...wanted, texture: shown.texture, point: shown.area(wanted.focus) ?? wanted.point }
  }

  /** The wanted slide with its texture, or nothing while a picture is loading. */
  function ready(time) {
    const source = picture(), texture = source && slides.get(source)
    if (source && !texture) return undefined
    if (wanted?.card) return painted(time, texture?.image)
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
  }
  return { set, ready, draw, settled: slides.settled, get isEmpty() { return !wanted } }
}
