/** What bars and lines share: a column for each value, its scale and its texts. */
import { font, ink, soft } from './style.mjs'
import { decimals, format } from './number.mjs'
import { fit, rise } from './text.mjs'

const head = 78, foot = 74
/** With more points the amounts no longer stand side by side. */
const crowded = 12

/** The middle of every column, and the vertical place of a value between the texts. A low box has less room for them. */
export function axis({ chart: { values } }, box, range) {
  const slot = box.width / values.length
  const most = box.height / 4, over = Math.min(head, most)
  const top = box.y + over, bottom = box.y + box.height - Math.min(foot, most)
  const least = range.low < 0 ? bottom - over : bottom
  const span = range.high - range.low || 1
  return {
    slot, top, bottom, middle: i => box.x + (i + .5) * slot,
    level: value => least - (value - range.low) / span * (least - top),
  }
}

export const values = ({ chart }) => chart.values.map(entry => entry.value)

/** The part of a column that belongs to its value, with both texts. Among many points it is wider than the column. */
export function areas(context, card, box) {
  const values = card.chart.values.map(entry => entry.value)
  const { slot, level, middle } = axis(card, box, { low: Math.min(0, ...values), high: Math.max(0, ...values) })
  const width = values.length > crowded ? Math.max(slot, 160) : slot * .88
  return values.map((value, i) => {
    const top = Math.min(level(value), level(0)) - head
    return { x: middle(i) - width / 2, y: top, width, height: box.y + box.height - top }
  })
}

/** One size for all amounts, at which the widest one stays in its column. */
function amountSize(context, amounts, slot) {
  const limits = { width: slot * .94, size: Math.min(56, slot * .3), least: 16, weight: 700 }
  return Math.min(...amounts.map(amount => fit(context, amount, limits).size))
}

/** Every how many points a line has a name, so that the names stay readable. Bars always have one. */
function rhythm(context, { kind, values }, slot) {
  if (kind !== 'line') return 1
  context.font = font(30, 500)
  return Math.max(1, Math.ceil(Math.max(...values.map(({ label }) => context.measureText(label).width)) / slot / .9))
}

/** The chosen point keeps its name, the ones around it make room. */
const named = (i, step, count, now) => Math.max(now.chosen(i),
  i % step ? 0 : 1 - Math.max(...Array.from({ length: count }, (_, k) => k !== i && Math.abs(k - i) < step ? now.chosen(k) : 0)))

/** With many points only the chosen one shows its amount, otherwise the last one. */
const counted = (i, count, now) => count <= crowded ? 1
  : Math.max(now.chosen(i), i === count - 1 ? 1 - Math.max(...Array.from({ length: count }, (_, k) => now.chosen(k))) : 0)

export function texts(context, { chart }, box, now, locale, { slot, middle, level }) {
  const { values, unit } = chart, count = values.length, step = rhythm(context, chart, slot)
  const digits = decimals(values.map(entry => entry.value), unit), amounts = values.map(entry => format(entry.value, digits, locale))
  const size = count > crowded ? 50 : amountSize(context, amounts, slot)
  values.forEach(({ label }, i) => {
    const progress = now.arrival(i), opacity = now.light(i), value = now.value(i)
    const isNamed = named(i, step, count, now), isCounted = counted(i, count, now)
    if (isNamed) {
      const name = fit(context, label, { width: slot * step * .94, size: step > 1 ? 36 : 44, least: 24, weight: 500 })
      rise(context, name, { x: middle(i), y: box.y + box.height - 58, colour: soft, progress, align: 'center', opacity: opacity * isNamed })
    }
    if (!isCounted) return
    const amount = { lines: [format(value, digits, locale)], size, weight: 700 }
    const y = value < 0 ? level(value) + 12 : level(value) - size * 1.35
    rise(context, amount, { x: middle(i), y, colour: ink, progress, align: 'center', opacity: opacity * isCounted, halo: '#0a1a27' })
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
