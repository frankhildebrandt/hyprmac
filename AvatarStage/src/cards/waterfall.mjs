/** Changes that lead from one amount to another. Every bar begins where the last one ended, a total stands on the ground. */
import { amountOf, axis, baseline, names, unitText } from './axis.mjs'
import { bar } from './bar.mjs'
import { decimals, extremes } from './number.mjs'
import { ratings } from './rating.mjs'
import { apart, ink } from './style.mjs'
import { fit, rise } from './text.mjs'

const head = 78

/** Only the changes glide. The totals follow from them. */
export const values = ({ chart }) => chart.values.map(({ value, total }) => total ? 0 : value)

/** A bar grows out of the end of the last one, so the amounts are there from the beginning. */
export const origins = values

const isSum = (chart, i) => i === 0 || Boolean(chart.values[i].total)

/** Where every bar begins and ends, and the range of all of them. The amounts never stand below. */
function spans(chart, change) {
  let level = 0
  const bars = chart.values.map((_, i) => {
    const from = isSum(chart, i) ? 0 : level
    level += change(i)
    return [from, level]
  })
  return { bars, range: { ...extremes(bars.flat()), below: 0 } }
}

export function areas(context, card, box) {
  const changes = values(card), { bars, range } = spans(card.chart, i => changes[i]), scale = axis(card, box, range)
  return bars.map((ends, i) => {
    const top = Math.max(box.y, scale.level(Math.max(...ends)) - head)
    return { x: scale.middle(i) - scale.slot * .44, y: top, width: scale.slot * .88, height: box.y + box.height - top }
  })
}

/** A thin line leads from the end of a bar to the next one. */
function link(context, y, from, to, progress) {
  context.fillStyle = `rgba(157,180,198,${.55 * progress})`
  context.fillRect(from, y - 1.5, (to - from) * progress, 3)
}

export function paint(context, card, box, now, locale) {
  const { chart, accent } = card, { bars, range } = spans(chart, now.value), scale = axis(card, box, range), width = Math.min(scale.slot * .7, 240), blocks = []
  const digits = decimals(chart.values.map(({ value }) => value), chart.unit)
  const written = (amount, i) => (isSum(chart, i) || amount <= 0 ? '' : '+') + amountOf(amount, digits, chart, locale)
  const size = Math.min(...chart.values.map(({ value }, i) => fit(context, written(value, i), { width: scale.slot * .94, size: Math.min(56, scale.slot * .3), least: 16, weight: 700 }).size))
  baseline(context, box, scale.level(0), now.enter(1))
  bars.forEach(([from, to], i) => {
    const arrival = now.arrival(i)
    if (!arrival) return
    const [start, end] = [from, from + (to - from) * arrival].map(scale.level), light = Math.min(1, arrival * 2) * now.light(i)
    const shape = { x: scale.middle(i) - width / 2, y: Math.min(start, end), width, height: Math.abs(end - start), light }
    shape.colour = isSum(chart, i) ? accent : to < from ? ratings.bad : ratings.good
    if (i) link(context, scale.level(bars[i - 1][1]), scale.middle(i - 1) + width / 2, shape.x, Math.min(1, arrival * 2))
    apart(context, () => {
      context.globalAlpha = light
      bar(context, { ...shape, corners: 8 })
    })
    blocks.push(shape)
    rise(context, { lines: [written(to - from, i)], size, weight: 700 }, { x: scale.middle(i), y: shape.y - size * 1.35, colour: ink, progress: arrival, align: 'center', opacity: now.light(i), halo: '#0a1a27' })
  })
  names(context, card, box, now, scale)
  unitText(context, card, box, now)
  return chart.solid ? blocks : []
}
