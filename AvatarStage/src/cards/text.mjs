/** Text that fits its place and rises line by line. */
import { apart, font } from './style.mjs'

/** Break between words and where the text itself does. The context already has the font. */
export const wrap = (context, text, width) => text.split('\n').flatMap(line => wrapped(context, line, width))

function wrapped(context, text, width) {
  const lines = []
  for (const word of text.split(/\s+/).filter(Boolean)) {
    const longer = lines.length ? lines.at(-1) + ' ' + word : word
    if (lines.length && context.measureText(longer).width <= width) lines[lines.length - 1] = longer
    else lines.push(word)
  }
  return lines
}

/** Up to three lines share their words evenly, so that no word stands alone. Longer texts stay as they are. */
function balanced(context, text, lines, width) {
  if (lines.length < 2 || lines.length > 3) return lines
  for (let best = lines, now = width * .97; ; now *= .97) {
    const next = wrap(context, text, now)
    if (next.length > lines.length || next.some(line => context.measureText(line).width > now)) return best
    best = next
  }
}

/** The largest size between two limits at which the text needs no more than the given lines. Its own breaks stay if there is room for them. */
export function fit(context, text, limits) {
  const block = fitted(context, text, limits)
  return block.isCut && text.includes('\n') ? fitted(context, text.replaceAll('\n', ' '), limits) : block
}

function fitted(context, text, { width, lines: most = 1, size, least = size * .5, weight }) {
  for (let now = size; ; now *= .94) {
    context.font = font(now, weight)
    const lines = wrap(context, text, width)
    const fits = lines.length <= most && lines.every(line => context.measureText(line).width <= width)
    if (fits) return { lines: balanced(context, text, lines, width), size: now, weight }
    if (now * .94 < least) return { lines: cut(context, lines, most, width), size: now, weight, isCut: true }
  }
}

/** One size for all of these texts, at which the longest one fits. */
export const common = (context, texts, limits) => Math.min(...texts.map(text => fit(context, text, limits).size))

/** All of these texts get the size of the longest one, as long as the others can still be read well. */
export function alike(context, texts) {
  const own = texts.map(({ text, limits }) => fit(context, text, limits).size), common = Math.min(...own)
  return texts.map(({ text, limits }, i) => fit(context, text, { ...limits, size: Math.max(common, own[i] * .7) }))
}

/** Dots show where words are missing, in a wide line as well as after the last one. */
function cut(context, lines, most, width) {
  return lines.slice(0, most).map((line, i) => {
    const isLast = i === most - 1 && lines.length > most
    return isLast || context.measureText(line).width > width ? shorten(context, line, width) : line
  })
}

const letters = new Intl.Segmenter()

/** An emoji is one letter here, even if it consists of several characters. */
function shorten(context, line, width) {
  const kept = [...letters.segment(line)].map(({ segment }) => segment)
  const text = () => kept.join('').trimEnd() + '…'
  while (kept.length > 1 && context.measureText(text()).width > width) kept.pop()
  return text()
}

export const leading = 1.18
export const heightOf = ({ lines, size }) => lines.length * size * leading
export function widthOf(context, { lines, size, weight }) {
  context.font = font(size, weight)
  return Math.max(0, ...lines.map(line => context.measureText(line).width))
}

/** The lines come up from behind their own baseline. y is the upper edge of the block. A halo keeps them readable on a drawing. */
export function rise(context, { lines, size, weight }, { x, y, colour, progress, align = 'left', opacity = 1, halo }) {
  lines.forEach((line, i) => {
    const shown = Math.min(1, Math.max(0, progress * (1 + .25 * i) - .25 * i))
    if (!shown) return
    apart(context, () => {
      context.globalAlpha *= shown * opacity
      context.font = font(size, weight)
      context.textAlign = align
      context.textBaseline = 'alphabetic'
      const base = y + size * (.92 + i * leading) + (1 - shown) * size * .55
      if (halo) {
        Object.assign(context, { strokeStyle: halo, lineWidth: size * .22, lineJoin: 'round' })
        context.strokeText(line, x, base)
      }
      context.fillStyle = colour
      context.fillText(line, x, base)
    })
  })
}
