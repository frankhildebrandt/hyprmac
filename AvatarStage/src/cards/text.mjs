/** Text that fits its place and rises line by line. */
import { apart, font } from './style.mjs'

/** Break between words. The context already has the font. */
export function wrap(context, text, width) {
  const lines = []
  for (const word of text.split(/\s+/).filter(Boolean)) {
    const longer = lines.length ? lines.at(-1) + ' ' + word : word
    if (lines.length && context.measureText(longer).width <= width) lines[lines.length - 1] = longer
    else lines.push(word)
  }
  return lines
}

/** The largest size between two limits at which the text needs no more than the given lines. */
export function fit(context, text, { width, lines: most = 1, size, least = size * .5, weight }) {
  for (let now = size; ; now *= .94) {
    context.font = font(now, weight)
    const lines = wrap(context, text, width)
    const fits = lines.length <= most && lines.every(line => context.measureText(line).width <= width)
    if (fits || now * .94 < least) return { lines: lines.slice(0, most).map(line => shorten(context, line, width)), size: now, weight }
  }
}

function shorten(context, line, width) {
  if (context.measureText(line).width <= width) return line
  let end = line.length
  while (end > 1 && context.measureText(line.slice(0, end) + '…').width > width) end--
  return line.slice(0, end) + '…'
}

export const leading = 1.18
export const heightOf = ({ lines, size }) => lines.length * size * leading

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
