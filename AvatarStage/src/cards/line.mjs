/** A line that is drawn from left to right with a light at its tip. */
import { apart, glowing, ink } from './style.mjs'
import { axis, baseline, texts, unitText } from './axis.mjs'

export { areas, values } from './axis.mjs'

/** The points up to a share of the way, the last one between two values. */
function trail(points, share) {
  const way = share * (points.length - 1), full = Math.floor(way), rest = way - full
  const shown = points.slice(0, full + 1), next = points[full + 1]
  if (next && rest) shown.push([0, 1].map(axis => points[full][axis] + (next[axis] - points[full][axis]) * rest))
  return shown
}

function trace(context, points) {
  context.beginPath()
  points.forEach(([x, y], i) => i ? context.lineTo(x, y) : context.moveTo(x, y))
}

export function paint(context, card, box, now, locale) {
  const scale = axis(card, box, now.range), { values } = card.chart, last = values.length - 1
  const points = values.map((_, i) => [scale.middle(i), scale.level(now.value(i))])
  baseline(context, box, scale.level(0), now.enter(1))
  const shown = trail(points, values.reduce((sum, _, i) => sum + (i ? now.arrival(i) : 0), 0) / Math.max(1, last))
  const tip = shown.at(-1)
  apart(context, () => {
    trace(context, shown)
    context.lineTo(tip[0], scale.level(0))
    context.lineTo(points[0][0], scale.level(0))
    const haze = context.createLinearGradient(0, scale.top, 0, scale.bottom)
    haze.addColorStop(0, card.accent + '66')
    haze.addColorStop(1, card.accent + '00')
    context.fillStyle = haze
    context.fill()
  })
  glowing(context, card.accent, 30, () => {
    trace(context, shown)
    Object.assign(context, { strokeStyle: card.accent, lineWidth: 11, lineJoin: 'round', lineCap: 'round' })
    context.stroke()
  })
  points.forEach((point, i) => dot(context, point, 13 * now.arrival(i), now.light(i), card.accent))
  if (tip !== points[last]) dot(context, tip, 16, 1, card.accent)
  texts(context, card, box, now, locale, scale)
  unitText(context, card, box, now)
}

function dot(context, [x, y], radius, light, colour) {
  if (!radius) return
  glowing(context, colour, 30, () => {
    context.globalAlpha = light
    context.fillStyle = ink
    context.beginPath()
    context.arc(x, y, radius, 0, 7)
    context.fill()
  })
}
