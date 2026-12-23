/** How many go on from step to step. Every bar is as wide as its value, between two bars stands the share that goes on. */
import { amountOf, isBeside, unitText } from './axis.mjs'
import { bar } from './bar.mjs'
import { decimals, format } from './number.mjs'
import { apart, ink, soft } from './style.mjs'
import { fit, heightOf, rise, widthOf } from './text.mjs'

/** The space between two bars as a share of their height, the largest height of a step, and the least width of a bar that shows something. */
const between = .75, highest = 190, thinnest = 6
const space = 40
/** A unit above the chart keeps this distance to the first name. */
const unitRoom = 34

export const values = ({ chart }) => chart.values.map(entry => entry.value)
/** Amounts and shares are right from the beginning, only the bars grow. */
export const origins = values

/** One size for all of these texts. */
function common(context, texts, limits) {
  const size = Math.min(...texts.map(text => fit(context, text, limits).size))
  return texts.map(text => fit(context, text, { ...limits, size }))
}

const amounts = ({ chart }, locale) => {
  const digits = decimals(chart.values.map(({ value }) => value), chart.unit)
  return value => amountOf(value, digits, chart, locale)
}

/** Names on the left, amounts on the right and the bars between them. */
function layout(context, card, box, locale) {
  const { values: steps, unit } = card.chart, above = unit && !isBeside(card.chart) ? unitRoom : 0, room = box.height - above
  const pitch = Math.min(highest, room / (steps.length - between / (1 + between))), high = pitch / (1 + between)
  const top = box.y + above + (room - pitch * steps.length + pitch - high) / 2, written = amounts(card, locale)
  const names = common(context, steps.map(({ label }) => label), { width: box.width * .25, size: Math.min(48, high * .74), least: 22, weight: 500 })
  const numbers = common(context, steps.map(({ value }) => written(value)), { width: box.width * .25, size: Math.min(58, high * .84), least: 22, weight: 700 })
  const [left, right] = [names, numbers].map(texts => Math.max(...texts.map(text => widthOf(context, text))) + space)
  return { high, gap: pitch - high, names, size: numbers[0].size, written, middle: box.x + (left + box.width - right) / 2, width: box.width - left - right, y: i => top + i * pitch }
}

export function areas(context, card, box) {
  const { high, y } = layout(context, card, box)
  return card.chart.values.map((_, i) => ({ x: box.x - 16, y: y(i) - 8, width: box.width + 32, height: high + 16 }))
}

/** A faint slope leads from the end of a bar to the next one. */
function slope(context, middle, [top, bottom], [from, to], colour) {
  context.fillStyle = colour + '2e'
  context.beginPath()
  for (const [i, [side, y]] of [[-from, top], [from, top], [to, bottom], [-to, bottom]].entries()) context[i ? 'lineTo' : 'moveTo'](middle + side / 2, y)
  context.fill()
}

/** Small shares keep a decimal, so that they do not look like nothing. */
const percent = (share, goal, locale) => format(share * 100, goal > 0 && goal < .01 ? 1 : 0, locale) + ' %'

export function paint(context, card, box, now, locale) {
  const { chart: { values: steps }, accent } = card, { high, gap, names, size, written, middle, width, y } = layout(context, card, box, locale)
  unitText(context, card, box, now)
  const most = Math.max(1e-9, now.range.high), wide = i => now.value(i) && Math.max(thinnest, width * now.value(i) / most) * now.arrival(i)
  steps.forEach(({ value }, i) => {
    const progress = now.arrival(i), opacity = now.light(i)
    if (!progress) return
    if (i) {
      const former = now.value(i - 1), type = { size: Math.min(40, gap * .72), weight: 600 }
      apart(context, () => {
        context.globalAlpha = progress * Math.max(opacity, now.light(i - 1))
        slope(context, middle, [y(i) - gap, y(i)], [wide(i - 1), wide(i)], accent)
      })
      const share = former > 0 && { ...type, lines: [percent(now.value(i) / former, value / steps[i - 1].value, locale)] }
      if (share) rise(context, share, { x: middle, y: y(i) - gap / 2 - heightOf(share) / 2, colour: soft, progress, align: 'center', opacity })
    }
    apart(context, () => {
      context.globalAlpha = Math.min(1, progress * 2) * opacity
      if (wide(i)) bar(context, { x: middle - wide(i) / 2, y: y(i), width: wide(i), height: high, colour: accent, corners: Math.min(10, wide(i) / 2) })
    })
    const amount = { lines: [written(now.value(i))], size, weight: 700 }
    rise(context, names[i], { x: box.x, y: y(i) + (high - heightOf(names[i])) / 2, colour: soft, progress, opacity })
    rise(context, amount, { x: box.x + box.width, y: y(i) + (high - heightOf(amount)) / 2, colour: ink, progress, align: 'right', opacity })
  })
}
