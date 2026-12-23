/** The names of the series with their colours. While an entry is chosen, each one also tells its amount there. */
import { apart, colourOf, ink, soft } from './style.mjs'
import { format } from './number.mjs'
import { fit, rise } from './text.mjs'

const chip = 30, gap = 18, usual = 56

export function legend(context, { chart: { series, values, unit }, accent }, box, now, { digits, locale }) {
  const count = series.length, distance = Math.min(usual, box.width / count * .15), measure = text => context.measureText(text).width
  const widest = series.map((_, s) => values.map(entry => format(entry.values[s], digits, locale)).reduce((a, b) => a.length < b.length ? b : a))
  /** All names share a size at which they and their largest amounts fit into the line. */
  const layout = size => {
    const note = unit ? fit(context, unit, { width: box.width * .2, size, weight: 500 }) : undefined, noteWidth = note ? measure(note.lines[0]) + distance : 0
    const limit = (box.width - noteWidth) / count - chip - 2 * gap - distance
    let x = box.x
    const items = series.map((name, s) => {
      const amount = fit(context, widest[s], { width: limit * .45, size, least: 10, weight: 700 }), amountWidth = measure(amount.lines[0])
      const text = fit(context, name, { width: limit - amountWidth, size, least: 22, weight: 500 }), width = measure(text.lines[0])
      const item = { x, text, amountSize: amount.size, end: x + chip + gap + width }
      x = item.end + gap + amountWidth + distance
      return item
    })
    return { items, note, size, amountSize: Math.min(...items.map(item => item.amountSize)) }
  }
  const { items, note, size, amountSize } = layout(38), progress = now.enter(2), top = box.y
  items.forEach(({ x, text, end }, s) => {
    apart(context, () => {
      context.globalAlpha = progress
      context.fillStyle = colourOf(s, accent)
      context.beginPath()
      context.roundRect(x, top + 8, chip, chip, 8)
      context.fill()
    })
    rise(context, text, { x: x + chip + gap, y: top + (size - text.size) * .9, colour: soft, progress })
    values.forEach((entry, i) => {
      const chosen = now.chosen(i)
      if (chosen) rise(context, { lines: [format(now.value(i * count + s), digits, locale)], size: amountSize, weight: 700 }, { x: end + gap, y: top + (size - amountSize) * .9, colour: ink, progress, opacity: chosen })
    })
  })
  if (note) rise(context, note, { x: box.x + box.width, y: top + (size - note.size) * .9, colour: soft, progress, align: 'right' })
}
