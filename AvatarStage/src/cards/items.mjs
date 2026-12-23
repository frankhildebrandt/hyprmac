/** A numbered list whose entries slide in one after the other. */
import { apart, font, glowing, ink } from './style.mjs'
import { fit, heightOf, rise } from './text.mjs'

const chip = .3

function rows({ items }, box) {
  const height = Math.min(200, box.height / items.length)
  return items.map((text, i) => ({ text, x: box.x, y: box.y + i * height, width: box.width, height }))
}
export const areas = (context, card, box) => rows(card, box).map(({ x, y, width, height, text }) => {
  const { lines } = fit(context, text, limits(width, height))
  const longest = Math.max(...lines.map(line => context.measureText(line).width))
  return { x: x - 20, y: y + height * .04, width: Math.min(width + 20, height + longest + 50), height: height * .92 }
})

const limits = (width, height) =>
  ({ width: width - height, lines: height > 130 ? 2 : 1, size: height * .4, least: height * .27, weight: 500 })

export function paint(context, card, box, now) {
  rows(card, box).forEach(({ text, x, y, width, height }, i) => {
    const arrival = now.arrival(i)
    if (!arrival) return
    apart(context, () => {
      context.globalAlpha = arrival * now.light(i)
      context.translate((1 - arrival) * -90, 0)
      const radius = chip * height, middle = y + height / 2
      glowing(context, card.accent, 34, () => {
        context.fillStyle = card.accent
        context.beginPath()
        context.arc(x + radius, middle, radius * (.6 + .4 * arrival), 0, 7)
        context.fill()
      })
      context.fillStyle = '#04202c'
      context.font = font(radius * 1.05, 700)
      context.textAlign = 'center'
      context.textBaseline = 'middle'
      context.fillText(String(i + 1), x + radius, middle + radius * .05)
      const block = fit(context, text, limits(width, height))
      rise(context, block, { x: x + height * .8, y: middle - heightOf(block) / 2, colour: ink, progress: 1 })
    })
  })
}
