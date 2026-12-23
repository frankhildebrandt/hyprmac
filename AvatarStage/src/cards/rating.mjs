/** Colours and strokes that say how something is going. */
import { sign } from '../notices/sign.mjs'
import { apart, glowing } from './style.mjs'

export const ratings = { good: '#4fe3aa', warning: '#ffc857', bad: '#ff6b81' }
const signs = { good: 'success', warning: 'warning', bad: 'error' }

/** A disc with a tick, an exclamation mark or a cross that draws itself. */
export function seal(context, rating, place, radius, progress) {
  if (!progress) return
  const colour = ratings[rating]
  glowing(context, colour, 24, faint => {
    context.fillStyle = faint(colour)
    context.beginPath()
    context.arc(...place, radius * Math.min(1, progress * 1.6), 0, 7)
    context.fill()
  })
  apart(context, () => {
    context.strokeStyle = '#04202c'
    sign(context, signs[rating], place, radius * .74, Math.max(0, progress * 1.6 - .6))
  })
}
