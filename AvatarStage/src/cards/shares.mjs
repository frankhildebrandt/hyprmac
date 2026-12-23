/** Columns of a flow to the right. A long word gets a wide column, so that it does not make all texts small. */
import { font } from './style.mjs'

/** The width of a text in up to that many lines, for every pixel of its size. */
export function widthOf(context, text, lines, weight) {
  context.font = font(100, weight)
  const words = text.split(/\s+/), measure = list => context.measureText(list.join(' ')).width / 100
  const breaks = lines > 1 ? words.slice(1).map((_, i) => Math.max(measure(words.slice(0, i + 1)), measure(words.slice(i + 1)))) : []
  return Math.min(measure(words), ...breaks)
}

/** needs are widths for every pixel of a text. All columns allow the same size of it and share what is left. */
export function shares(needs, room, { least, most, size }) {
  const sum = list => list.reduce((all, next) => all + next, 0), limited = width => Math.min(Math.max(width, least), most)
  let widths
  do {
    widths = needs.map(need => limited(need * size))
    size *= .97
  } while (sum(widths) > room && size > 1)
  const scale = Math.min(1, room / sum(widths)), rest = Math.max(0, room - sum(widths)) / needs.length
  return widths.map(width => Math.min(width * scale + rest, most))
}
