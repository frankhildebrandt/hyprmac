/** A line that is drawn from left to right with a light at its tip. */
import { axis, baseline, texts, unitText } from './axis.mjs'
import { band, dot, progressOf, stroke, trail } from './trace.mjs'

export { areas, values } from './axis.mjs'

export function paint(context, card, box, now, locale) {
  const scale = axis(card, box, now.range), { values } = card.chart, last = values.length - 1
  const points = values.map((_, i) => [scale.middle(i), scale.level(now.value(i))])
  baseline(context, box, scale.level(0), now.enter(1))
  const shown = trail(points, progressOf(values.length, now)), tip = shown.at(-1), zero = scale.level(0)
  const haze = context.createLinearGradient(0, scale.top, 0, scale.bottom)
  haze.addColorStop(0, card.accent + '66')
  haze.addColorStop(1, card.accent + '00')
  band(context, shown, [[points[0][0], zero], [tip[0], zero]], haze)
  stroke(context, shown, card.accent)
  points.forEach((point, i) => dot(context, point, 13 * now.arrival(i), now.light(i), card.accent))
  if (tip !== points[last]) dot(context, tip, 16, 1, card.accent)
  texts(context, card, box, now, locale, scale)
  unitText(context, card, box, now)
}
