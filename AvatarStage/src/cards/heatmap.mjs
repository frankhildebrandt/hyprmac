/** A table of colours: a row for every entry, a column for every series. The brighter a cell, the higher its value. */
import { MathUtils } from 'three'
import { decimals, format } from './number.mjs'
import { apart, blend, ink, soft } from './style.mjs'
import { fit, heightOf, rise, widthOf } from './text.mjs'

const { clamp } = MathUtils
const dark = '#11303f', onLight = '#04202c'
const legendHeight = 66, headHeight = 56, highest = 170
/** Smaller amounts cannot be read from a distance. */
const readable = 22
/** From this share on, dark amounts are easier to read than light ones. */
const half = .5

export const values = ({ chart }) => chart.values.flatMap(entry => entry.values)
/** The colours are right from the beginning, only the cells appear one after the other. */
export const origins = values

/** One size for all of these texts. */
const common = (context, texts, limits) => Math.min(...texts.map(text => fit(context, text, limits).size))

function layout(context, { chart }, box) {
  const rows = chart.values.length, columns = chart.series.length, top = box.y + legendHeight + headHeight
  const high = Math.min(highest, (box.y + box.height - top) / rows)
  const limits = { width: box.width * .24, size: Math.min(44, high * .5), least: 20, weight: 500 }
  const size = common(context, chart.values.map(({ label }) => label), limits)
  const labels = chart.values.map(({ label }) => fit(context, label, { ...limits, size }))
  const left = box.x + Math.max(...labels.map(label => widthOf(context, label))) + 28
  return { top, high, wide: (box.x + box.width - left) / columns, left, labels, gap: Math.min(8, high * .12) }
}

export function areas(context, card, box) {
  const { top, high } = layout(context, card, box)
  return card.chart.values.map((_, i) => ({ x: box.x - 12, y: top + i * high, width: box.width + 24, height: high }))
}

/** The names of the columns. If they are too wide, only every second or third one is written. */
function heads(context, { series }, now, { top, left, wide }) {
  const limits = { size: 36, least: 24, weight: 500 }, size = common(context, series, { ...limits, width: wide * .9 })
  const widest = Math.max(...series.map(text => widthOf(context, { lines: [text], size, weight: 500 }))), step = Math.ceil(widest * 1.1 / wide)
  series.forEach((text, k) => {
    if (k % step === 0) rise(context, { lines: [text], size, weight: 500 }, { x: left + (k + .5) * wide, y: top - 14 - size * 1.1, colour: soft, progress: now.enter(2), align: 'center' })
  })
}

/** What the darkest and the brightest colour mean. */
function scale(context, { chart, accent }, box, now, [low, high]) {
  const type = { size: 34, weight: 500 }, progress = now.enter(2), from = { ...type, lines: [low] }, to = { ...type, lines: [chart.unit ? `${high} ${chart.unit}` : high] }
  const right = box.x + box.width, width = 260, x = right - widthOf(context, to) - 18 - width
  const colours = context.createLinearGradient(x, 0, x + width, 0)
  colours.addColorStop(0, dark)
  colours.addColorStop(1, accent)
  apart(context, () => {
    context.globalAlpha = progress
    context.fillStyle = colours
    context.fillRect(x, box.y + 8, width, 22)
  })
  rise(context, from, { x: x - 18, y: box.y, colour: soft, progress, align: 'right' })
  rise(context, to, { x: right, y: box.y, colour: soft, progress, align: 'right' })
}

export function paint(context, card, box, now, locale) {
  const { chart, accent } = card, columns = chart.series.length, place = layout(context, card, box), { top, left, high, wide, gap, labels } = place
  const amounts = values(card), digits = decimals(amounts, chart.unit), shown = amounts.map((_, k) => now.value(k)), written = amount => format(amount, digits, locale)
  const low = Math.min(...shown), range = Math.max(...shown) - low || 1
  const size = common(context, amounts.map(written), { width: (wide - gap) * .84, size: Math.min(46, high * .44), least: 8, weight: 600 })
  scale(context, card, box, now, [low, low + range].map(written))
  heads(context, chart, now, place)
  labels.forEach((label, i) => {
    const arrival = now.arrival(i), light = now.light(i), y = top + i * high
    if (!arrival) return
    rise(context, label, { x: box.x, y: y + (high - heightOf(label)) / 2, colour: soft, progress: arrival, opacity: light })
    for (let k = 0; k < columns; k++) {
      /** A row fills up from the left. */
      const share = (shown[i * columns + k] - low) / range, alpha = clamp(arrival * 2 - k / columns, 0, 1) * light
      if (!alpha) continue
      apart(context, () => {
        context.globalAlpha = alpha
        context.fillStyle = blend([[dark, 1 - share], [accent, share]])
        context.beginPath()
        context.roundRect(left + k * wide + gap / 2, y + gap / 2, wide - gap, high - gap, Math.min(10, high * .14))
        context.fill()
      })
      const text = { lines: [written(shown[i * columns + k])], size, weight: 600 }
      if (size >= readable) rise(context, text, { x: left + (k + .5) * wide, y: y + (high - heightOf(text)) / 2, colour: share < half ? ink : onLight, progress: 1, align: 'center', opacity: alpha })
    }
  })
}
