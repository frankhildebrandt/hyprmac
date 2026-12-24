/**
 * Listens to a canvas and remembers every text with its place, so that the words of a painted page can still be found
 * and copied. All lengths are shares of the canvas. y is the baseline.
 */

/** How far the baseline of capitals lies below their middle, as a share of the size. */
const middle = .35
const starts = { center: .5, right: 1, end: 1 }

export function listen({ context, width, height }) {
  const words = [], write = context.fillText.bind(context)
  context.fillText = (text, x, y, ...most) => {
    write(text, x, y, ...most)
    const { a, d, e, f } = context.getTransform(), size = parseFloat(context.font.match(/([\d.]+)px/)[1])
    const wide = Math.min(context.measureText(text).width, ...most), left = x - wide * (starts[context.textAlign] ?? 0)
    const base = y + (context.textBaseline === 'middle' ? size * middle : 0)
    if (text.trim()) words.push({ text, x: (a * left + e) / width, y: (d * base + f) / height, width: a * wide / width, size: d * size / height })
  }
  return words
}
