/** Shares of a whole as a ring with a legend. */
import { apart, colourOf, glowing, ink, soft } from './style.mjs'
import { decimals, format } from './number.mjs'
import { fit, rise } from './text.mjs'

function layout({ chart: { values } }, box) {
  const radius = Math.min(box.height / 2, box.width * .24) - 20, left = box.x + 2 * radius + 170
  const height = Math.min(130, box.height / values.length), top = box.y + (box.height - height * values.length) / 2
  return {
    radius, middle: [box.x + radius + 30, box.y + box.height / 2],
    rows: values.map((_, i) => ({ x: left, y: top + i * height, width: box.x + box.width - left, height })),
  }
}
export const values = ({ chart }) => chart.values.map(entry => entry.value)
export const areas = (context, card, box) =>
  layout(card, box).rows.map(({ x, y, width, height }) => ({ x: x - 20, y: y + 4, width: width + 20, height: height - 8 }))

export function paint(context, card, box, now, locale) {
  const { values, unit } = card.chart, { radius, middle, rows } = layout(card, box)
  const amounts = values.map((_, i) => Math.max(0, now.value(i))), digits = decimals(values.map(entry => entry.value), unit)
  const whole = Math.max(1e-9, values.reduce((sum, entry) => sum + entry.value, 0), amounts.reduce((a, b) => a + b, 0))
  if (unit !== '%') centre(context, card, amounts, { middle, radius, digits, locale }, now)
  let angle = -Math.PI / 2
  rows.forEach(({ x, y, width, height }, i) => {
    const colour = colourOf(i, card.accent), sweep = amounts[i] / whole * 2 * Math.PI * now.arrival(i), light = now.light(i)
    if (sweep > .001) arc(context, middle, radius, angle, sweep, colour, light)
    angle += sweep
    const line = y + height / 2, size = Math.min(58, height * .5), progress = now.arrival(i)
    if (!progress) return
    apart(context, () => {
      context.globalAlpha = progress * light
      context.fillStyle = colour
      context.beginPath()
      context.roundRect(x, line - 19, 38, 38, 10)
      context.fill()
    })
    const amount = format(amounts[i], digits, locale) + (unit ? ' ' + unit : '')
    const value = fit(context, amount, { width: width * .4, size, weight: 700 })
    const name = fit(context, values[i].label, { width: width * .52 - 60, size: size * .9, weight: 500 })
    rise(context, name, { x: x + 70, y: line - name.size * .6, colour: soft, progress, opacity: light })
    rise(context, value, { x: x + width, y: line - value.size * .6, colour: ink, progress, align: 'right', opacity: light })
  })
}

/** The sum stands in the middle, or the share of the chosen part. */
function centre(context, { chart: { values, unit } }, amounts, { middle: [x, y], radius, digits, locale }, now) {
  const sum = amounts.reduce((a, b) => a + b, 0), progress = now.enter(3)
  const write = (text, opacity) => {
    const words = fit(context, text, { width: radius * 1.15, size: radius * .36, least: radius * .12, weight: 700 })
    rise(context, words, { x, y: y - words.size * .6, colour: ink, progress, align: 'center', opacity })
  }
  write(format(sum, digits, locale) + (unit ? ' ' + unit : ''), 1 - values.reduce((all, _, i) => all + now.chosen(i), 0))
  amounts.forEach((amount, i) => {
    if (now.chosen(i)) write(format(100 * amount / Math.max(1e-9, sum), 0, locale) + ' %', now.chosen(i))
  })
}

/** A chosen part shines and is a little thicker. */
function arc(context, [x, y], radius, start, sweep, colour, light) {
  const gap = Math.min(.03, sweep / 4)
  glowing(context, colour, 28 * light, () => {
    context.globalAlpha = light
    context.strokeStyle = colour
    context.lineWidth = radius * .3
    context.beginPath()
    context.arc(x, y, radius * .84, start + gap / 2, start + sweep - gap / 2)
    context.stroke()
  })
}
