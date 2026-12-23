/** How many go on from step to step. Every bar is as wide as its value, between two bars stands the share that goes on. */
import { MathUtils } from 'three'
import { amountOf, isBeside, unitText } from './axis.mjs'
import { bar } from './bar.mjs'
import { held } from './moment.mjs'
import { decimals, format } from './number.mjs'
import { apart, ink, soft } from './style.mjs'
import { fit, heightOf, rise, widthOf } from './text.mjs'

const { lerp } = MathUtils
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

/** The room for amounts up to this one. It grows with their digits, but without a jump at 10, 100 and so on. */
function amountRoom(context, box, written, high, largest) {
  const digits = Math.log10(Math.max(1, largest)), less = Math.floor(digits)
  const [from, to] = [less, less + 1].map(more => {
    const [text] = common(context, [written(Math.round(8 / 9 * 10 ** (more + 1)))], { width: box.width * .25, size: Math.min(58, high * .84), least: 22, weight: 700 })
    return { size: text.size, wide: widthOf(context, text) }
  })
  return { size: lerp(from.size, to.size, digits - less), wide: lerp(from.wide, to.wide, digits - less) }
}

/** Names on the left, amounts on the right and the bars between them. */
function layout(context, card, box, locale, now) {
  const { values: steps, unit } = card.chart, above = unit && !isBeside(card.chart) ? unitRoom : 0, room = box.height - above
  const pitch = Math.min(highest, room / (steps.length - between / (1 + between))), high = pitch / (1 + between)
  const top = box.y + above + (room - pitch * steps.length + pitch - high) / 2, written = amounts(card, locale)
  const names = common(context, steps.map(({ label }) => label), { width: box.width * .25, size: Math.min(48, high * .74), least: 22, weight: 500 })
  const amount = amountRoom(context, box, written, high, Math.max(...now ? steps.map((_, i) => now.value(i)) : values(card))), left = Math.max(...names.map(text => widthOf(context, text))) + space, right = amount.wide + space
  return { high, gap: pitch - high, names, size: amount.size, written, middle: box.x + (left + box.width - right) / 2, width: box.width - left - right, y: i => top + i * pitch }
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

/** A small share or a small loss keeps a decimal, so that it does not look like nothing. */
const percent = (share, goal, locale) => share > 0 && share < .001 ? `< ${format(.1, 1, locale)} %`
  : format(share * 100, goal < .01 && goal > 0 || goal > .99 && goal < 1 ? 1 : 0, locale) + ' %'

/** A share moves to the next one itself, as two moving amounts give any number. Without a step before it fades. */
function fading(from, goal, share) {
  if (goal === undefined) return from && { ...from, opacity: from.opacity * (1 - share) }
  return from ? { share: lerp(from.share, goal, share), goal, opacity: lerp(from.opacity, 1, share) } : { share: goal, goal, opacity: share }
}

/** Which share of the step before goes on. */
const shareOf = (i, now) => now.glide(list => list[i - 1] > 0 ? list[i] / list[i - 1] : undefined, i, fading)

/** The value of the widest bar. */
const scaleOf = now => Math.max(1e-9, now.range.high, now.glide(list => Math.max(...list), 0, held))

export function paint(context, card, box, now, locale) {
  const { chart: { values: steps }, accent } = card, { high, gap, names, size, written, middle, width, y } = layout(context, card, box, locale, now)
  unitText(context, card, box, now)
  const most = scaleOf(now), wide = i => now.value(i) && Math.max(thinnest, width * now.value(i) / most) * now.arrival(i)
  steps.forEach((_, i) => {
    const progress = now.arrival(i), opacity = now.light(i)
    if (!progress) return
    if (i) {
      const going = shareOf(i, now)
      apart(context, () => {
        context.globalAlpha = progress * Math.max(opacity, now.light(i - 1))
        slope(context, middle, [y(i) - gap, y(i)], [wide(i - 1), wide(i)], accent)
      })
      const text = going && { lines: [percent(going.share, going.goal, locale)], size: Math.min(40, gap * .72), weight: 600 }
      if (text) rise(context, text, { x: middle, y: y(i) - gap / 2 - heightOf(text) / 2, colour: soft, progress, align: 'center', opacity: opacity * going.opacity })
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
