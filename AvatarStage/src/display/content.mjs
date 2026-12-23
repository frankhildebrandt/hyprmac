/** What the glass can show: a picture that loads or a card that is painted. */
import { card } from '../cards/card.mjs'
import { pictures } from '../pictures.mjs'

export function contents(report, load, createCard = card) {
  const slides = pictures(report, load), cards = new Map()
  let wanted

  function set(next) {
    wanted = next
    slides.use(next?.card ? undefined : next?.source)
  }

  /** The card of a source lives on while its values change. */
  function painted(time) {
    if (!cards.has(wanted.source)) cards.set(wanted.source, createCard())
    const shown = cards.get(wanted.source)
    shown.set(wanted, time)
    return { ...wanted, texture: shown.texture, point: shown.area(wanted.focus) ?? wanted.point }
  }

  /** The wanted slide with its texture, or nothing while the picture is loading. */
  function ready(time) {
    if (wanted?.card) return painted(time)
    const texture = slides.get(wanted?.source)
    return texture && { ...wanted, texture }
  }

  function draw(time, isShown) {
    slides.release(isShown)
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
