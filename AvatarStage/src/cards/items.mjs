/** A numbered list whose entries slide in one after the other. */
import { apart, font, glowing, ink } from './style.mjs'
import { fit, heightOf, rise } from './text.mjs'

const chip = .3

function rows({ items }, box) {
  const height = Math.min(230, box.height / items.length)
  return items.map((text, i) => ({ text, x: box.x, y: box.y + i * height, width: box.width, height }))
}
export const areas = (context, card, box) => rows(card, box).map(({ x, y, width, height, text }) => {
  const { lines } = block(context, text, width, height)
  const longest = Math.max(...lines.map(line => context.measureText(line).width))
  return { x: x - 20, y: y + height * .04, width: Math.min(width + 20, height + longest + 50), height: height * .92 }
})

/** A low row has room for one line, which may be larger in return. A long text takes one line more. */
function block(context, text, width, height) {
  const isHigh = height > 130, room = { width: width - height, weight: 500 }
  const usual = fit(context, text, { ...room, lines: isHigh ? 2 : 1, size: Math.min(84, height * (isHigh ? .4 : .47)), least: height * .27 })
  return usual.isCut ? fit(context, text, { ...room, lines: isHigh ? 3 : 2, size: height * (isHigh ? .27 : .36), least: height * .17 }) : usual
}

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
      const words = block(context, text, width, height)
      rise(context, words, { x: x + height * .8, y: middle - heightOf(words) / 2, colour: ink, progress: 1 })
    })
  })
}
