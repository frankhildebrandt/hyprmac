/** The names of the series with their colours. While an entry is chosen, each one also tells its amount there. */
import { MathUtils } from 'three'
import { apart, colourOf, ink, soft } from './style.mjs'
import { decimals, format } from './number.mjs'
import { fit, rise } from './text.mjs'

const { lerp } = MathUtils
const chip = 30, gap = 18, usual = 56, size = 38

/** A number gets its digits early and loses them late. Its room therefore grows fast at first and shrinks fast at the end. */
const roomy = (from, to, share) => lerp(from, to, to > from ? 1 - (1 - share) ** 4 : share ** 4)

/** The names move together with the room that their amounts need. */
const moved = (from, to, share) => from ? {
  amountSize: lerp(from.amountSize, to.amountSize, share),
  items: to.items.map((item, s) => {
    const { x, size, width } = from.items[s]
    return { ...item, x: roomy(x, item.x, share), size: lerp(size, item.size, share), width: lerp(width, item.width, share) }
  }),
} : to

export function legend(context, { chart: { series, values, unit }, accent }, box, now, { digits, locale }) {
  const count = series.length, distance = Math.min(usual, box.width / count * .15), measure = text => context.measureText(text).width
  const note = unit ? fit(context, unit, { width: box.width * .2, size, weight: 500 }) : undefined, noteWidth = note ? measure(note.lines[0]) + distance : 0
  const limit = (box.width - noteWidth) / count - chip - 2 * gap - distance
  /** All names share a size at which they and their largest amounts in a list of values fit into the line. */
  const layout = list => {
    const amounts = list.slice(0, values.length * count), places = decimals(amounts, unit)
    const widest = series.map((_, s) => values.map((_, i) => format(amounts[i * count + s], places, locale)).reduce((a, b) => a.length < b.length ? b : a))
    let x = box.x
    const items = series.map((name, s) => {
      const amount = fit(context, widest[s], { width: limit * .45, size, least: 10, weight: 700 }), amountWidth = measure(amount.lines[0])
      const text = fit(context, name, { width: limit - amountWidth, size, least: 22, weight: 500 }), width = measure(text.lines[0])
      const item = { x, text, size: text.size, width, amountSize: amount.size }
      x += chip + 2 * gap + width + amountWidth + distance
      return item
    })
    return { items, amountSize: Math.min(...items.map(item => item.amountSize)) }
  }
  const { items, amountSize } = now.glide(layout, 0, moved), progress = now.enter(2), top = box.y
  items.forEach(({ x, text, size: textSize, width }, s) => {
    apart(context, () => {
      context.globalAlpha = progress
      context.fillStyle = colourOf(s, accent)
      context.beginPath()
      context.roundRect(x, top + 8, chip, chip, 8)
      context.fill()
    })
    rise(context, { ...text, size: textSize }, { x: x + chip + gap, y: top + (size - textSize) * .9, colour: soft, progress })
    values.forEach((entry, i) => {
      const chosen = now.chosen(i)
      if (chosen) rise(context, { lines: [format(now.value(i * count + s), digits, locale)], size: amountSize, weight: 700 }, { x: x + chip + 2 * gap + width, y: top + (size - amountSize) * .9, colour: ink, progress, opacity: chosen })
    })
  })
  if (note) rise(context, note, { x: box.x + box.width, y: top + (size - note.size) * .9, colour: soft, progress, align: 'right' })
}
