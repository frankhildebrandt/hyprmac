/** Columns that grow out of the base line. Those of a solid chart are also blocks for the display. */
import { apart, glowing } from './style.mjs'
import { axis, baseline, texts, unitText } from './axis.mjs'

export { areas, values } from './axis.mjs'

export function paint(context, card, box, now, locale) {
  const scale = axis(card, box, now.range), zero = scale.level(0), blocks = []
  baseline(context, box, zero, now.enter(1))
  card.chart.values.forEach((_, i) => {
    const arrival = now.arrival(i), width = Math.min(scale.slot * .62, 240)
    if (!arrival) return
    const end = zero + (scale.level(now.value(i)) - zero) * arrival, light = Math.min(1, arrival * 2) * now.light(i)
    const place = { x: scale.middle(i) - width / 2, y: Math.min(end, zero), width, height: Math.abs(zero - end) }
    blocks.push({ ...place, colour: card.accent, light })
    apart(context, () => {
      context.globalAlpha = light
      glowing(context, card.accent, 26, faint => {
        const paintwork = context.createLinearGradient(0, end, 0, zero)
        paintwork.addColorStop(0, faint(card.accent))
        paintwork.addColorStop(1, faint(card.accent + '55'))
        context.fillStyle = paintwork
        context.beginPath()
        const corner = end < zero ? [14, 14, 0, 0] : [0, 0, 14, 14]
        context.roundRect(place.x, place.y, width, place.height, corner)
        context.fill()
      })
    })
  })
  texts(context, card, box, now, locale, scale)
  unitText(context, card, box, now)
  return card.chart.solid ? blocks : []
}
