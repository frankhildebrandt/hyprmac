/** Several series in one chart: bars side by side or on top of each other, lines, or areas on top of each other. */
import { axis, baseline, names } from './axis.mjs'
import { legend } from './legend.mjs'
import { decimals, format } from './number.mjs'
import { apart, colourOf, glowing, ink } from './style.mjs'
import { fit, rise } from './text.mjs'
import { band, dot, progressOf, stroke, trail } from './trace.mjs'

const head = 88
const round = { above: [10, 10, 0, 0], below: [0, 0, 10, 10], none: 0 }
const sum = list => list.reduce((a, b) => a + b, 0)
const plot = box => ({ ...box, y: box.y + head, height: box.height - head })

/** All values entry by entry. The sums of a stack follow, so that its scale reaches up to them. */
export const values = ({ chart: { values, stacked } }) =>
  [...values.flatMap(entry => entry.values), ...stacked ? values.map(entry => sum(entry.values)) : []]

/** An entry takes the whole height, because its values can lie anywhere. One of many is wider than its slot, so that its name fits. */
export function areas(context, card, box) {
  const { slot, middle } = axis(card, plot(box), { low: 0, high: 1 }), width = Math.max(slot * .94, 150)
  return card.chart.values.map((_, i) =>
    ({ x: Math.min(box.x + box.width - width, Math.max(box.x, middle(i) - width / 2)), y: box.y + head, width, height: box.height - head }))
}

/** The lower and upper value of every part of an entry. */
function parts(chart, now, i) {
  const count = chart.series.length, amounts = chart.series.map((_, s) => now.value(i * count + s))
  let end = 0
  return amounts.map(amount => chart.stacked ? [end, end += amount] : [0, amount])
}

function bar(context, { x, width, top, bottom, colour, corners }) {
  glowing(context, colour, 18, faint => {
    const paintwork = context.createLinearGradient(0, top, 0, bottom)
    paintwork.addColorStop(0, faint(colour))
    paintwork.addColorStop(1, faint(colour + '88'))
    context.fillStyle = paintwork
    context.beginPath()
    context.roundRect(x, top, width, bottom - top, corners)
    context.fill()
  })
}

/** The answer are the places of all bars. */
function bars(context, { chart, accent }, scale, now, { digits, locale }) {
  const blocks = []
  const { series, stacked } = chart, wide = Math.min(scale.slot * .8, (stacked ? 1 : series.length) * 170), width = stacked ? wide : wide / series.length
  const all = chart.values.flatMap(entry => stacked ? [sum(entry.values)] : entry.values)
  const size = Math.min(...all.map(value => fit(context, format(value, digits, locale), { width: width * (stacked ? 1.2 : .92), size: 46, least: 14, weight: 700 }).size))
  const write = (value, x, y, more) => rise(context, { lines: [format(value, digits, locale)], size, weight: 700 },
    { x, y, colour: ink, align: 'center', ...more })
  chart.values.forEach((_, i) => {
    const arrival = now.arrival(i)
    if (!arrival) return
    const left = scale.middle(i) - wide / 2, list = parts(chart, now, i)
    const light = Math.min(1, arrival * 2) * now.light(i)
    apart(context, () => {
      context.globalAlpha = light
      list.forEach(([from, to], s) => {
        const [zero, end] = [from, to].map(value => scale.level(0) + (scale.level(value) - scale.level(0)) * arrival)
        const x = left + (stacked ? 0 : s * width + 3), gap = stacked && s ? 3 : 0, corners = to < from ? round.below : stacked && s < list.length - 1 ? round.none : round.above
        const shape = { x, width: width - (stacked ? 0 : 6), top: Math.min(zero, end), bottom: Math.max(zero, end) - gap, colour: colourOf(s, accent), corners }
        if (shape.bottom > shape.top) {
          bar(context, shape)
          blocks.push({ ...shape, y: shape.top, height: shape.bottom - shape.top, light })
        }
        if (!stacked && size >= 18) write(to, x + width / 2 - 3, to < 0 ? end + 8 : end - size * 1.3, { progress: arrival })
      })
      const top = list.at(-1)[1]
      if (stacked) write(top, scale.middle(i), scale.level(0) + (scale.level(top) - scale.level(0)) * arrival - size * 1.35, { progress: arrival })
    })
  })
  return blocks
}

function lines(context, { chart, accent }, scale, now) {
  const { values, series, stacked } = chart, share = progressOf(values.length, now), entries = values.map((_, i) => parts(chart, now, i))
  const edge = (s, end) => trail(entries.map((entry, i) => [scale.middle(i), scale.level(entry[s][end])]), share)
  values.forEach((_, i) => {
    context.fillStyle = `rgba(157,180,198,${.4 * now.chosen(i)})`
    if (now.chosen(i)) context.fillRect(scale.middle(i) - 1.5, scale.top, 3, scale.level(0) - scale.top)
  })
  series.forEach((_, s) => {
    const colour = colourOf(s, accent), upper = edge(s, 1)
    if (stacked) band(context, upper, edge(s, 0), colour + '5a')
    stroke(context, upper, colour, stacked ? 6 : 9)
    const radius = values.length > 12 ? 0 : stacked ? 7 : 10
    values.forEach((_, i) => dot(context, [scale.middle(i), scale.level(entries[i][s][1])], Math.max(radius, 14 * now.chosen(i)) * now.arrival(i), now.light(i), colour))
  })
}

export function paint(context, card, box, now, locale) {
  const { chart } = card, inner = plot(box), digits = decimals(chart.values.flatMap(entry => entry.values), chart.unit)
  const high = chart.stacked ? Math.max(...chart.values.map((_, i) => parts(chart, now, i).at(-1)[1])) : 0
  const scale = axis(card, inner, { low: now.range.low, high: Math.max(now.range.high, high) })
  legend(context, card, box, now, { digits, locale })
  baseline(context, inner, scale.level(0), now.enter(1))
  if (chart.kind === 'line') lines(context, card, scale, now)
  const blocks = chart.kind === 'line' ? [] : bars(context, card, scale, now, { digits, locale })
  names(context, card, inner, now, scale)
  return chart.solid ? blocks : []
}
