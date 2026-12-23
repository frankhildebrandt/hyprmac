/** Changes that lead from one amount to another. Every bar begins where the last one ended, a total stands on the ground. */
import { amountOf, axis, baseline, names, unitText } from './axis.mjs'
import { bar } from './bar.mjs'
import { decimals } from './number.mjs'
import { ratings } from './rating.mjs'
import { apart, ink } from './style.mjs'
import { fit, rise } from './text.mjs'

const head = 78

/** The amount that every entry leads to. */
export const values = ({ chart }) => chart.values.reduce((levels, { value, total }) => [...levels, total ? value : (levels.at(-1) ?? 0) + value], [])

/** A bar grows out of the end of the last one, so the amounts are there from the beginning. */
export const origins = values

const isSum = (chart, i) => i === 0 || Boolean(chart.values[i].total)
/** A total always has the amount of the entry before it, also while that one still moves. */
const source = (chart, i) => i && chart.values[i].total ? source(chart, i - 1) : i
const spans = (chart, level) => chart.values.map((_, i) => [isSum(chart, i) ? 0 : level(source(chart, i - 1)), level(source(chart, i))])

export function areas(context, card, box) {
  const levels = values(card), scale = axis(card, box, { low: Math.min(0, ...levels), high: Math.max(0, ...levels) })
  return spans(card.chart, i => levels[i]).map((ends, i) => {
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
  const { chart, accent } = card, scale = axis(card, box, now.range), width = Math.min(scale.slot * .7, 240), blocks = []
  const digits = decimals(chart.values.map(({ value }) => value), chart.unit)
  const written = (amount, i) => (isSum(chart, i) || amount <= 0 ? '' : '+') + amountOf(amount, digits, chart, locale)
  const size = Math.min(...chart.values.map(({ value }, i) => fit(context, written(value, i), { width: scale.slot * .94, size: Math.min(56, scale.slot * .3), least: 16, weight: 700 }).size))
  baseline(context, box, scale.level(0), now.enter(1))
  spans(chart, now.value).forEach(([from, to], i) => {
    const arrival = now.arrival(i)
    if (!arrival) return
    const [start, end] = [from, from + (to - from) * arrival].map(scale.level), light = Math.min(1, arrival * 2) * now.light(i)
    const shape = { x: scale.middle(i) - width / 2, y: Math.min(start, end), width, height: Math.abs(end - start), light }
    shape.colour = isSum(chart, i) ? accent : to < from ? ratings.bad : ratings.good
    if (i) link(context, scale.level(now.value(source(chart, i - 1))), scale.middle(i - 1) + width / 2, shape.x, Math.min(1, arrival * 2))
    apart(context, () => {
      context.globalAlpha = light
      bar(context, { ...shape, corners: 8 })
    })
    blocks.push(shape)
    const isBelow = Math.max(from, to) <= 0, y = isBelow ? shape.y + shape.height + 14 : shape.y - size * 1.35
    rise(context, { lines: [written(to - from, i)], size, weight: 700 }, { x: scale.middle(i), y, colour: ink, progress: arrival, align: 'center', opacity: now.light(i), halo: '#0a1a27' })
  })
  names(context, card, box, now, scale)
  unitText(context, card, box, now)
  return chart.solid ? blocks : []
}
