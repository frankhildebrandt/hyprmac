/** One large number that counts up to its value. */
import { ink, glowing, soft } from './style.mjs'
import { fit, rise } from './text.mjs'

const money = /^([€$£]|(EUR|USD|GBP|CHF)\b)/

/** As many decimals as the values need, at most two. Money has two or none. */
export const decimals = (values, unit = '') => (money.test(unit) ? [0] : [0, 1]).find(
  digits => values.every(value => Math.abs(value * 10 ** digits - Math.round(value * 10 ** digits)) < 1e-6)) ?? 2

export const format = (value, digits, locale) =>
  value.toLocaleString(locale, { minimumFractionDigits: digits, maximumFractionDigits: digits })

/** The ends of a scale with zero. below is 1 if amounts need room under the lowest bar, and moves like a value. */
export const extremes = values => ({ low: Math.min(0, ...values), high: Math.max(0, ...values), below: Number(values.some(value => value < 0)) })

/** The width of a number that counts, without the tremble of its different digits. The context already has the font. */
const steadyWidth = (context, text) => context.measureText(text.replace(/\d/g, '0')).width

/** A counting number with its size and width. While it is longer than its goal, it is smaller. */
export function counting(context, value, goal, limits) {
  const final = fit(context, goal, limits), wide = steadyWidth(context, value)
  const scale = Math.min(1, limits.width / wide)
  return { ...final, lines: [value], size: final.size * scale, width: wide * scale }
}

export const areas = () => []
export const values = ({ number }) => [number.value]

export function paint(context, { number, accent }, box, now, locale) {
  const digits = decimals([number.value], number.unit), unitWidth = number.unit ? .3 * box.width : 0
  const limits = { width: box.width - unitWidth, size: Math.min(400, box.height * .82), weight: 700, least: 90 }
  const final = counting(context, format(now.value(0), digits, locale), format(number.value, digits, locale), limits)
  const y = box.y + (box.height - final.size * 1.1) / 2, progress = now.enter(1)
  glowing(context, accent, 60 * progress, faint =>
    rise(context, final, { x: box.x, y, colour: faint(ink, progress), progress }))
  if (number.unit) {
    const unit = fit(context, number.unit, { width: box.width - final.width - 50, size: final.size * .3, weight: 500, least: 40 })
    rise(context, unit, { x: box.x + final.width + 45, y: y + final.size * .92 - unit.size * .92, colour: soft, progress: now.enter(3) })
  }
  context.fillStyle = accent
  context.fillRect(box.x, y + final.size * 1.12, final.width * now.enter(2), 10)
}
