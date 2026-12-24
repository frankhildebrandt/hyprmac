/** Measurements before and after a change. Each has its own scale, and its factor stands beside it. */
import { bar } from './bar.mjs'
import { decimals, format } from './number.mjs'
import { pointer } from './pointer.mjs'
import { apart, blend, glowing, ground, ink, legible, ratings, soft } from './style.mjs'
import { alike, fit, heightOf, rise, widthOf } from './text.mjs'

const highest = 230, gap = 40, least = 20
/** The distance of an amount from its bar and from the goal. */
const beside = 18, clear = 14
/** From twice as much or half on, a factor says more than a share. */
const large = 2

export const values = ({ changes }) => changes.flatMap(({ before, after, goal }) => [before, after, goal ?? 0])

/** At first nothing has changed yet. */
export const origins = ({ changes }) => changes.flatMap(({ before, goal }) => [before, before, goal ?? 0])

export function areas(context, { changes }, box) {
  const height = Math.min(highest, box.height / changes.length), top = box.y + .4 * (box.height - height * changes.length)
  return changes.map((_, i) => ({ x: box.x, y: top + i * height, width: box.width, height }))
}

const factorOf = (before, after) => Math.max(before, after) / Math.min(before, after)
const isLarge = ({ before, after }) => after > 0 && factorOf(before, after) >= large

/** Two shares differ by points. A percentage of them would mislead. */
const difference = ({ unit }, before, after) => unit === '%' ? [Math.abs(after - before), ''] : [Math.abs(after - before) / before * 100, ' %']

/** The change in words. Without an amount before there is nothing to compare with. */
function resultOf(change, before, after, locale) {
  if (!change.before || !before) return
  const [amount, sign] = isLarge(change) ? [factorOf(before, after), '×'] : difference(change, before, after)
  const rounded = Number(amount.toFixed(amount < 10 ? 1 : 0))
  return format(rounded, decimals([rounded]), locale) + sign
}

function colourOf({ before, after, better }, accent) {
  if (!better || before === after) return accent
  return ratings[after < before === (better === 'lower') ? 'good' : 'bad']
}

/** The goal crosses both bars, and its amount stands below them. */
function goalMark(context, words, { x, y, height, right }, progress) {
  apart(context, () => {
    context.globalAlpha *= progress
    context.fillStyle = ink
    context.fillRect(x - 2, y - 6, 4, height + 14)
  })
  const half = widthOf(context, words) / 2
  rise(context, words, { x: Math.min(x, right - half), y: y + height + 8, colour: soft, progress, align: 'center' })
}

/** An amount stands beside its bar, or behind the goal if that would cross it. */
function amountBeside(context, { most, end }, wide, goal) {
  const isCrossed = goal && end + beside - clear < goal.end && end + beside + widthOf(context, most) + clear > goal.end
  return Math.max(wide + beside, isCrossed ? goal.shown + clear : 0)
}

function measurement(context, change, { name, amounts, goal, below, shown, scale, room, result, colour }, { x, y, width, height }, progress) {
  const left = x + width * .28 + gap, right = x + width * .8 - gap, thick = Math.min(54, height * .27), space = thick * .22
  const both = 2 * thick + space, top = y + (height - both - below) / 2, most = Math.max(change.before, change.after, change.goal ?? 0) || 1
  const longer = value => Math.max(3, room * value / scale * progress)
  const mark = goal && { shown: room * shown[2] / scale, end: room * change.goal / most }
  rise(context, name, { x, y: top + (both - heightOf(name)) / 2, colour: ink, progress })
  amounts.forEach(({ now }, k) => {
    const wide = longer(shown[k]), at = top + k * (thick + space)
    bar(context, { x: left, y: at, width: wide, height: thick, colour: k ? colour : blend([[soft, .5], [ground, .5]]), corners: Math.min(8, wide / 2) })
    const place = { most: amounts[k].most, end: room * [change.before, change.after][k] / most }
    rise(context, now, { x: left + amountBeside(context, place, wide, mark), y: at + (thick - heightOf(now)) / 2, colour: k ? ink : soft, progress })
  })
  if (goal) goalMark(context, goal, { x: left + mark.shown, y: top, height: both, right }, progress)
  if (!result) return
  const end = x + width, middle = top + both / 2, way = Math.sign(change.after - change.before)
  if (way) pointer(context, way, { x: end - widthOf(context, result) - result.size * .42, y: middle, half: result.size * .22, colour })
  glowing(context, colour, 24, faint =>
    rise(context, result, { x: end, y: middle - heightOf(result) / 2, colour: faint(legible(colour)), progress, align: 'right' }))
}

/** The amounts of a measurement in words, now and at the end, and its goal. */
function amountsOf(context, change, shown, size, width, locale) {
  const { before, after, goal, unit } = change, digits = decimals([before, after, goal ?? 0], unit)
  const said = value => format(value, digits, locale) + (unit ? ' ' + unit : '')
  const limits = { width: width * .6, size, least, weight: 600 }
  return {
    amounts: [before, after].map((value, k) => {
      const most = fit(context, said(value), limits)
      return { most, now: fit(context, said(shown[k]), { ...limits, size: most.size }) }
    }),
    goal: goal !== undefined && fit(context, said(shown[2]), { width, size: Math.max(least, size * .72), least, weight: 500 }),
  }
}

export function paint(context, card, box, now, locale) {
  const { changes } = card, places = areas(context, card, box), { width, height } = places[0], inner = width * .52 - 2 * gap
  const names = alike(context, changes.map(({ text }) => ({ text, limits: { width: width * .28, lines: 2, size: Math.min(46, height * .3), least, weight: 600 } })))
  const results = alike(context, changes.map(change => ({
    text: resultOf(change, change.before, change.after, locale) ?? '', limits: { width: width * .2 - 60, size: Math.min(110, height * .6), least: 34, weight: 700 },
  })))
  const visible = changes.map((_, i) => [0, 1, 2].map(k => now.value(3 * i + k)))
  const words = changes.map((change, i) => amountsOf(context, change, visible[i], Math.min(40, height * .2), inner, locale))
  /** All longest bars have the same length, and all rows the same distance. */
  const room = inner - beside - Math.max(...words.flatMap(({ amounts }) => amounts.map(({ most }) => widthOf(context, most))))
  const below = Math.max(0, ...words.map(({ goal }) => goal ? heightOf(goal) : 0))
  changes.forEach((change, i) => {
    const arrival = now.arrival(i), shown = visible[i], result = resultOf(change, shown[0], shown[1], locale)
    if (!arrival) return
    apart(context, () => {
      context.globalAlpha = arrival * now.light(i)
      context.translate(0, (1 - arrival) * 40)
      measurement(context, change, {
        ...words[i], name: names[i], below, room, shown, scale: Math.max(...shown) || 1, colour: colourOf(change, card.accent),
        result: result && { ...results[i], lines: [result] },
      }, places[i], arrival)
    })
  })
}
