/** Two or three sides of a comparison next to each other. */
import { ratings, seal } from './rating.mjs'
import { apart, ink } from './style.mjs'
import { fit, heightOf, rise } from './text.mjs'

const gap = 44, padding = 46, head = 104

export const areas = (context, { columns }, box) => {
  const width = (box.width - gap * (columns.length - 1)) / columns.length
  return columns.map((_, i) => ({ x: box.x + i * (width + gap), y: box.y, width, height: box.height }))
}

/** All columns share the height of a point, so that they can be compared line by line. Few points get more of it. */
function lineHeight({ columns }, box) {
  const top = columns.some(column => column.title) ? head : padding * .6
  return { top, height: Math.min(230, (box.height - top - padding * .6) / Math.max(...columns.map(column => column.items.length))) }
}

function bullet(context, rating, colour, place, radius, progress) {
  if (rating) return seal(context, rating, place, radius, progress)
  context.fillStyle = colour
  context.beginPath()
  context.arc(...place, radius * .4 * progress, 0, 7)
  context.fill()
}

export function paint(context, card, box, now) {
  const { top, height } = lineHeight(card, box), places = areas(context, card, box)
  card.columns.forEach(({ title, items, rating }, i) => {
    const arrival = now.arrival(i), { x, y, width, height: high } = places[i], colour = ratings[rating] ?? card.accent
    if (!arrival) return
    apart(context, () => {
      context.globalAlpha = arrival * now.light(i)
      context.translate((1 - arrival) * (i ? 70 : -70), 0)
      const depth = context.createLinearGradient(0, y, 0, y + high)
      depth.addColorStop(0, colour + '26')
      depth.addColorStop(1, colour + '08')
      context.fillStyle = depth
      context.beginPath()
      context.roundRect(x, y, width, high, 24)
      context.fill()
      context.fillStyle = colour
      context.fillRect(x + padding, y, (width - 2 * padding) * arrival, 6)
      if (title) {
        const name = fit(context, title, { width: width - 2 * padding, size: 54, least: 30, weight: 700 })
        rise(context, name, { x: x + padding, y: y + 62 - heightOf(name) / 2, colour, progress: arrival })
      }
      items.forEach(({ text, rating: own }, k) => {
        const middle = y + top + (k + .5) * height, radius = Math.min(34, height * .22)
        const size = Math.min(70, height * (height > 120 ? .38 : .42)), left = x + padding + radius * 2 + 28
        const words = fit(context, text, { width: x + width - padding - left, lines: height > 84 ? 2 : 1, size, least: size * .55, weight: 500 })
        const progress = Math.min(1, Math.max(0, now.enter(3 + i + k)))
        bullet(context, own, colour, [x + padding + radius, middle], radius, progress)
        rise(context, words, { x: left, y: middle - heightOf(words) / 2, colour: ink, progress })
      })
    })
  })
}
