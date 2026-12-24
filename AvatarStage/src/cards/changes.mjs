/** Measurements before and after a change. Each has its own scale, and its factor stands beside it. */
import { MathUtils } from 'three'
import { bar } from './bar.mjs'
import { decimals, format } from './number.mjs'
import { pointer } from './pointer.mjs'
import { apart, blend, glowing, ground, ink, legible, ratings, soft } from './style.mjs'
import { alike, fit, heightOf, rise, widthOf } from './text.mjs'

const { lerp } = MathUtils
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

/** Few digits, but enough for a small share. */
const rounded = amount => Number(amount.toFixed(amount >= 10 ? 0 : amount >= .1 ? 1 : 2))

/** A factor, a share or the points between two shares. Without an amount before there is nothing to compare with. */
function resultOf(before, after, unit) {
  if (!before) return
  if (after && factorOf(before, after) >= large) return { amount: factorOf(before, after), sign: '×' }
  return unit === '%' ? { amount: Math.abs(after - before), sign: '' } : { amount: Math.abs(after - before) / before * 100, sign: ' %' }
}

const said = ({ amount, sign }, locale) => format(rounded(amount), decimals([rounded(amount)]), locale) + sign

/** A result glides to the next one of its kind. Between a share and a factor there is nothing. */
const between = (from, to, share) => from && to && from.sign === to.sign ? { ...to, amount: lerp(from.amount, to.amount, share) } : to

/** 1 for more, -1 for less and 0 if the difference is too small to be shown. */
function wayOf({ before, after, unit }) {
  const result = resultOf(before, after, unit)
  return result && !rounded(result.amount) ? 0 : Math.sign(after - before)
}

function colourOf(change, accent) {
  const way = wayOf(change)
  return change.better && way ? ratings[way < 0 === (change.better === 'lower') ? 'good' : 'bad'] : accent
}

/** The usual digits, or more of them as long as a small amount would be wrong. */
function digitsOf(amounts, unit) {
  const usual = decimals(amounts, unit), isWrong = digits => amounts.some(amount => Math.abs(Number(amount.toFixed(digits)) - amount) > amount * .05)
  return [0, 1, 2, 3, 4].map(more => usual + more).find((digits, i) => i === 4 || !isWrong(digits))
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
  const end = x + width, middle = top + both / 2, way = wayOf(change)
  if (way) pointer(context, way, { x: end - widthOf(context, result) - result.size * .42, y: middle, half: result.size * .22, colour })
  glowing(context, colour, 24, faint =>
    rise(context, result, { x: end, y: middle - heightOf(result) / 2, colour: faint(legible(colour)), progress, align: 'right' }))
}

/** The amounts of a measurement in words, now and at the end, and its goal. */
function amountsOf(context, change, shown, size, width, locale) {
  const { before, after, goal, unit } = change, digits = digitsOf([before, after, goal ?? 0], unit)
  const worded = value => format(value, digits, locale) + (unit ? ' ' + unit : '')
  const limits = { width: width * .6, size, least, weight: 600 }
  return {
    amounts: [before, after].map((value, k) => {
      const most = fit(context, worded(value), limits)
      return { most, now: fit(context, worded(shown[k]), { ...limits, size: most.size }) }
    }),
    goal: goal !== undefined && fit(context, worded(shown[2]), { width, size: Math.max(least, size * .72), least, weight: 500 }),
  }
}

export function paint(context, card, box, now, locale) {
  const { changes } = card, places = areas(context, card, box), { width, height } = places[0], inner = width * .52 - 2 * gap
  const names = alike(context, changes.map(({ text }) => ({ text, limits: { width: width * .28, lines: 2, size: Math.min(46, height * .3), least, weight: 600 } })))
  const results = alike(context, changes.map(({ before, after, unit }) => ({
    text: before ? said(resultOf(before, after, unit), locale) : '', limits: { width: width * .2 - 60, size: Math.min(110, height * .6), least: 34, weight: 700 },
  })))
  const visible = changes.map((_, i) => [0, 1, 2].map(k => now.value(3 * i + k)))
  const words = changes.map((change, i) => amountsOf(context, change, visible[i], Math.min(40, height * .2), inner, locale))
  /** All longest bars have the same length, and all rows the same distance. */
  const room = inner - beside - Math.max(...words.flatMap(({ amounts }) => amounts.map(({ most }) => widthOf(context, most))))
  const below = Math.max(0, ...words.map(({ goal }) => goal ? heightOf(goal) : 0))
  changes.forEach((change, i) => {
    const arrival = now.arrival(i), shown = visible[i], result = now.glide(list => resultOf(list[3 * i], list[3 * i + 1], change.unit), i, between)
    if (!arrival) return
    apart(context, () => {
      context.globalAlpha = arrival * now.light(i)
      context.translate(0, (1 - arrival) * 40)
      measurement(context, change, {
        ...words[i], name: names[i], below, room, shown, scale: Math.max(...shown) || 1, colour: colourOf(change, card.accent),
        result: result && fit(context, said(result, locale), { width: width * .2 - 60, size: results[i].size, least, weight: 700 }),
      }, places[i], arrival)
    })
  })
}
