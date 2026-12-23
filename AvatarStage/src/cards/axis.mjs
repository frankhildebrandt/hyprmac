/** What bars and lines share: a column for each value, its scale and its texts. */
import { font, ink, soft } from './style.mjs'
import { decimals, format } from './number.mjs'
import { fit, rise } from './text.mjs'

const head = 78, foot = 74

/** Columns with their left edge, and the vertical place of a value between the texts. A low box has less room for them. */
export function axis({ chart: { values } }, box, range) {
  const slot = box.width / values.length
  const most = box.height / 4, over = Math.min(head, most)
  const top = box.y + over, bottom = box.y + box.height - Math.min(foot, most)
  const least = range.low < 0 ? bottom - over : bottom
  const span = range.high - range.low || 1
  return {
    slot, top, bottom, left: i => box.x + i * slot, middle: i => box.x + (i + .5) * slot,
    level: value => least - (value - range.low) / span * (least - top),
  }
}

export const values = ({ chart }) => chart.values.map(entry => entry.value)

/** The part of a column that belongs to its value, with both texts. */
export function areas(context, card, box) {
  const values = card.chart.values.map(entry => entry.value)
  const { slot, level, left } = axis(card, box, { low: Math.min(0, ...values), high: Math.max(0, ...values) })
  return values.map((value, i) => {
    const top = Math.min(level(value), level(0)) - head
    return { x: left(i) + slot * .06, y: top, width: slot * .88, height: box.y + box.height - top }
  })
}

/** One size for all amounts, at which the widest one stays in its column. */
function amountSize(context, amounts, slot) {
  const limits = { width: slot * .94, size: Math.min(56, slot * .3), least: 16, weight: 700 }
  return Math.min(...amounts.map(amount => fit(context, amount, limits).size))
}

export function texts(context, { chart: { values } }, box, now, locale, { slot, middle, level }) {
  const digits = decimals(values.map(entry => entry.value))
  const size = amountSize(context, values.map(entry => format(entry.value, digits, locale)), slot)
  values.forEach(({ label }, i) => {
    const progress = now.arrival(i), opacity = now.light(i), value = now.value(i)
    const name = fit(context, label, { width: slot * .94, size: 44, least: 24, weight: 500 })
    rise(context, name, { x: middle(i), y: box.y + box.height - 58, colour: soft, progress, align: 'center', opacity })
    if (values.length > 12) return
    const amount = { lines: [format(value, digits, locale)], size, weight: 700 }
    const y = value < 0 ? level(value) + 12 : level(value) - size * 1.35
    rise(context, amount, { x: middle(i), y, colour: ink, progress, align: 'center', opacity, halo: '#0a1a27' })
  })
}

export function baseline(context, box, y, progress) {
  context.fillStyle = 'rgba(157,180,198,.4)'
  context.fillRect(box.x, y - 1.5, box.width * progress, 3)
}

/** The unit stands once above the chart, on the side of the heading. */
export function unitText(context, { chart: { unit } }, box, now) {
  if (!unit) return
  context.font = font(38, 500)
  rise(context, { lines: [unit], size: 38, weight: 500 },
    { x: box.x, y: box.y - 58, colour: soft, progress: now.enter(2) })
}
