/** What bars and lines share: a column for each value, its scale and its texts. */
import { font, ink, soft } from './style.mjs'
import { decimals, extremes, format } from './number.mjs'
import { fit, rise } from './text.mjs'

const head = 78, foot = 74
/** A block comes towards the audience and covers a little of what is below it. */
const depth = 28
/** With more points the amounts no longer stand side by side. */
const crowded = 12
/** The size of the names if some are missing, and of an amount that stands alone. */
const thinned = 36, single = 50

/** Up to this number of columns there is room for a unit beside every amount. */
const roomy = 8

/** A short unit such as % or km stands beside the amounts, unless many of them stand side by side. */
export const isBeside = ({ unit, values: { length } }) => Boolean(unit) && unit.length <= 3 && (length <= roomy || length > crowded)
export const amountOf = (value, digits, chart, locale) => format(value, digits, locale) + (isBeside(chart) ? ' ' + chart.unit : '')

/** The middle of every column, and the vertical place of a value between the texts. A low box has less room for them. */
export function axis({ chart: { values, solid } }, box, range) {
  const slot = box.width / values.length
  const most = box.height / 4, over = Math.min(head, most)
  const top = box.y + over, bottom = box.y + box.height - Math.min(foot + (solid ? depth : 0), most)
  const least = bottom - over * (range.below ?? 0)
  const span = range.high - range.low || 1
  return {
    slot, top, bottom, middle: i => box.x + (i + .5) * slot,
    level: value => least - (value - range.low) / span * (least - top),
  }
}

export const values = ({ chart }) => chart.values.map(entry => entry.value)

/** The middle of a text that would otherwise leave the box at its side. */
function inside(context, { lines, size, weight }, x, box) {
  context.font = font(size, weight)
  const half = context.measureText(lines[0]).width / 2
  return Math.min(box.x + box.width - half, Math.max(box.x + half, x))
}

/** The left and right end of a point with its name and its amount, which are wider than its column. */
function reach(context, { label, value }, middle, digits, chart, box) {
  const ends = [{ lines: [label], size: thinned, weight: 500 }, { lines: [amountOf(value, digits, chart)], size: single, weight: 700 }].map(text => {
    const x = inside(context, text, middle, box), half = context.measureText(text.lines[0]).width / 2
    return [x - half, x + half]
  })
  return [Math.min(...ends.map(([from]) => from)) - 14, Math.max(...ends.map(([, to]) => to)) + 14]
}

/** The part of a column that belongs to its value, with both texts. */
export function areas(context, card, box) {
  const { values, unit } = card.chart, amounts = values.map(entry => entry.value), digits = decimals(amounts, unit)
  const { slot, level, middle } = axis(card, box, extremes(amounts))
  return values.map((entry, i) => {
    const top = Math.min(level(entry.value), level(0)) - head
    const [from, to] = values.length > crowded ? reach(context, entry, middle(i), digits, card.chart, box) : [-.44, .44].map(share => middle(i) + share * slot)
    return { x: from, y: top, width: to - from, height: box.y + box.height - top }
  })
}

/** One size for all of these texts, at which the widest one stays in its column. */
const common = (context, texts, limits) => Math.min(...texts.map(text => fit(context, text, limits).size))

/**
 * Every how many points a line has a name, so that the names stay readable. The first and the last one
 * may move inwards by half of their width. Bars always have a name.
 */
function rhythm(context, { kind, values }, slot) {
  context.font = font(thinned, 500)
  const widest = Math.max(...values.map(({ label }) => context.measureText(label).width))
  return kind !== 'line' || widest < slot ? 1 : Math.max(2, Math.ceil(1.55 * widest / slot - .5))
}

/** The chosen point keeps its name, the ones around it make room. */
const named = (i, step, count, now) => Math.max(now.chosen(i),
  i % step ? 0 : 1 - Math.max(...Array.from({ length: count }, (_, k) => k !== i && Math.abs(k - i) < step ? now.chosen(k) : 0)))

/** With many points only the chosen one shows its amount, otherwise the last one. */
const counted = (i, count, now) => count <= crowded ? 1
  : Math.max(now.chosen(i), i === count - 1 ? 1 - Math.max(...Array.from({ length: count }, (_, k) => now.chosen(k))) : 0)

/** The upper edge of an amount at the end of its bar. */
export const beside = (end, size, isBelow) => isBelow ? end + 18 : end - size * 1.35

/** An amount that changes its side fades out at the old one and appears at the new one, so that it never crosses its bar. */
export function turning(from, isBelow, share) {
  if (!from || from.isBelow === isBelow) return { isBelow, opacity: from ? from.opacity + (1 - from.opacity) * share : 1 }
  return share < .5 ? { ...from, opacity: from.opacity * (1 - 2 * share) } : { isBelow, opacity: 2 * share - 1 }
}

/** Whether an amount stands below its value. That is also where a line comes only from above, so that it would cross the amount. */
function isBelow(card, box, amounts, i, size) {
  if (amounts[i] < 0) return true
  const isValley = card.chart.kind === 'line' && [amounts[i - 1], amounts[i + 1]].every(next => next === undefined || next > amounts[i])
  return isValley && beside(axis(card, box, extremes(amounts)).level(amounts[i]), size, true) + size * 1.1 < box.y + box.height - 58
}

/** The name of every column below the chart. */
export function names(context, { chart }, box, now, { slot, middle }) {
  const { values } = chart, count = values.length, step = rhythm(context, chart, slot)
  const limits = { width: slot * step * .94, least: 24, weight: 500 }
  limits.size = step > 1 ? thinned : common(context, values.map(({ label }) => label), { ...limits, size: 44 })
  values.forEach(({ label }, i) => {
    const isNamed = named(i, step, count, now)
    if (!isNamed) return
    const name = fit(context, label, limits)
    rise(context, name, { x: inside(context, name, middle(i), box), y: box.y + box.height - 58, colour: soft, progress: now.arrival(i), align: 'center', opacity: now.light(i) * isNamed })
  })
}

/** The amounts. A valley of a line that still rises from the bottom stays above the names. */
export function texts(context, card, box, now, locale, scale) {
  const { chart } = card, { values, unit } = chart, count = values.length, { slot, middle, level } = scale, lowest = box.y + box.height - 58
  const digits = decimals(values.map(entry => entry.value), unit), amounts = values.map(entry => amountOf(entry.value, digits, chart, locale))
  const size = count > crowded ? single
    : common(context, amounts, { width: slot * .94, size: Math.min(56, slot * .3), least: 16, weight: 700 })
  names(context, card, box, now, scale)
  values.forEach((_, i) => {
    const progress = now.arrival(i), opacity = now.light(i), value = now.value(i), isCounted = counted(i, count, now)
    if (!isCounted) return
    const amount = { lines: [amountOf(value, digits, chart, locale)], size, weight: 700 }
    const side = now.glide(list => isBelow(card, box, list, i, size), i, turning), below = beside(level(value), size, side.isBelow)
    const y = value < 0 ? below : Math.min(below, lowest - size * 1.1)
    rise(context, amount, { x: inside(context, amount, middle(i), box), y, colour: ink, progress, align: 'center', opacity: opacity * isCounted * side.opacity, halo: '#0a1a27' })
  })
}

export function baseline(context, box, y, progress) {
  context.fillStyle = 'rgba(157,180,198,.4)'
  context.fillRect(box.x, y - 1.5, box.width * progress, 3)
}

/** A unit that does not stand beside the amounts stands once above the chart, on the side of the heading. */
export function unitText(context, { chart }, box, now) {
  const { unit } = chart
  if (!unit || isBeside(chart)) return
  context.font = font(38, 500)
  rise(context, { lines: [unit], size: 38, weight: 500 },
    { x: box.x, y: box.y - 58, colour: soft, progress: now.enter(2) })
}
