/** Colours and strokes that say how something is going. */
import { sign } from '../notices/sign.mjs'
import { apart, disc, over, ratings } from './style.mjs'

const signs = { good: 'success', warning: 'warning', bad: 'error' }

/** A disc with a tick, an exclamation mark or a cross that draws itself. */
export function seal(context, rating, place, radius, progress) {
  if (!progress) return
  const colour = ratings[rating]
  disc(context, place, radius * Math.min(1, progress * 1.6), colour, 24)
  apart(context, () => {
    context.strokeStyle = over(colour)
    sign(context, signs[rating], place, radius * .74, Math.max(0, progress * 1.6 - .6))
  })
}
