/** How many go on from step to step. Every bar is as wide as its value, between two bars stands the share that goes on. */
import { MathUtils } from 'three'
import { amountOf, isBeside, unitText } from './axis.mjs'
import { bar } from './bar.mjs'
import { decimals, format } from './number.mjs'
import { apart, ink, soft } from './style.mjs'
import { fit, heightOf, rise, widthOf } from './text.mjs'

const { clamp, lerp } = MathUtils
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

/** How far the largest amount is on its way from the former number of digits to the next one. */
function digitsOf(former, next, now) {
  const [from, to, at] = [former, next, next.map((_, i) => now.value(i))].map(list => Math.log10(Math.max(1, ...list)))
  return from === to ? now.settled(0) : clamp((at - from) / (to - from), 0, 1)
}

/** The room of the amounts. It grows and shrinks together with their digits. */
function amountRoom(context, card, box, written, high, now) {
  const next = values(card), former = next.map((value, i) => now?.former(i) ?? value), share = now ? digitsOf(former, next, now) : 1
  const [from, to] = [former, next].map(list => {
    const texts = common(context, list.map(written), { width: box.width * .25, size: Math.min(58, high * .84), least: 22, weight: 700 })
    return { size: texts[0].size, wide: Math.max(...texts.map(text => widthOf(context, text))) }
  })
  return { size: lerp(from.size, to.size, share), wide: lerp(from.wide, to.wide, share) }
}

/** Names on the left, amounts on the right and the bars between them. */
function layout(context, card, box, locale, now) {
  const { values: steps, unit } = card.chart, above = unit && !isBeside(card.chart) ? unitRoom : 0, room = box.height - above
  const pitch = Math.min(highest, room / (steps.length - between / (1 + between))), high = pitch / (1 + between)
  const top = box.y + above + (room - pitch * steps.length + pitch - high) / 2, written = amounts(card, locale)
  const names = common(context, steps.map(({ label }) => label), { width: box.width * .25, size: Math.min(48, high * .74), least: 22, weight: 500 })
  const amount = amountRoom(context, card, box, written, high, now), left = Math.max(...names.map(text => widthOf(context, text))) + space, right = amount.wide + space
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

/** Which share of the step before goes on. It moves from the former to the next share itself, as two moving amounts give any number. */
function shareOf(i, steps, now) {
  const share = value => value(i - 1) > 0 ? value(i) / value(i - 1) : undefined
  const next = share(k => steps[k].value), former = share(k => now.former(k) ?? steps[k].value), settled = now.settled(i)
  if (next === undefined && former === undefined) return
  return { share: lerp(former ?? next, next ?? former, settled), goal: next ?? former, opacity: next === undefined ? 1 - settled : former === undefined ? settled : 1 }
}

/** The value of the widest bar. Bars that fall to nothing keep the former scale. */
function scaleOf(steps, now) {
  const next = Math.max(...steps.map(({ value }) => value)), former = Math.max(...steps.map(({ value }, i) => now.former(i) ?? value))
  return Math.max(1e-9, now.range.high, lerp(former || next, next || former, now.settled(0)))
}

export function paint(context, card, box, now, locale) {
  const { chart: { values: steps }, accent } = card, { high, gap, names, size, written, middle, width, y } = layout(context, card, box, locale, now)
  unitText(context, card, box, now)
  const most = scaleOf(steps, now), wide = i => now.value(i) && Math.max(thinnest, width * now.value(i) / most) * now.arrival(i)
  steps.forEach((_, i) => {
    const progress = now.arrival(i), opacity = now.light(i)
    if (!progress) return
    if (i) {
      const going = shareOf(i, steps, now)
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
