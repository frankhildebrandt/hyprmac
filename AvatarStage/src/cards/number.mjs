/** One large number that counts up to its value. */
import { ink, glowing, soft } from './style.mjs'
import { fit, rise } from './text.mjs'

const money = /^([€$£]|(EUR|USD|GBP|CHF)\b)/

/** As many decimals as the values need, at most two. Money has two or none. */
export const decimals = (values, unit = '') => (money.test(unit) ? [0] : [0, 1]).find(
  digits => values.every(value => Math.abs(value * 10 ** digits - Math.round(value * 10 ** digits)) < 1e-6)) ?? 2

export const format = (value, digits, locale) =>
  value.toLocaleString(locale, { minimumFractionDigits: digits, maximumFractionDigits: digits })

/** The width of a number that counts, without the tremble of its different digits. The context already has the font. */
export const steadyWidth = (context, text) => context.measureText(text.replace(/\d/g, '0')).width

export const areas = () => []
export const values = ({ number }) => [number.value]

export function paint(context, { number, accent }, box, now, locale) {
  const digits = decimals([number.value], number.unit), unitWidth = number.unit ? .3 * box.width : 0
  const limits = { width: box.width - unitWidth, size: Math.min(400, box.height * .82), weight: 700, least: 90 }
  const final = fit(context, format(number.value, digits, locale), limits)
  const amount = format(now.value(0), digits, locale), width = Math.min(limits.width, steadyWidth(context, amount))
  const y = box.y + (box.height - final.size * 1.1) / 2, progress = now.enter(1)
  glowing(context, accent, 60 * progress, () =>
    rise(context, { ...final, lines: [amount] }, { x: box.x, y, colour: ink, progress }))
  if (number.unit) {
    const unit = fit(context, number.unit, { width: box.width - width - 50, size: final.size * .3, weight: 500, least: 40 })
    rise(context, unit, { x: box.x + width + 45, y: y + final.size * .92 - unit.size * .92, colour: soft, progress: now.enter(3) })
  }
  context.fillStyle = accent
  context.fillRect(box.x, y + final.size * 1.12, Math.min(box.width, width) * now.enter(2), 10)
}
