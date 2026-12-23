/** Source code in colours. Its lines are the entries of the card. */
import { apart, ink, mono, soft } from './style.mjs'
import { tokens } from './syntax.mjs'

const colours = { word: '#ff8fb8', text: '#9be6a8', number: '#ffc46b', note: '#7189a0' }
const gutter = 3.2, leading = 1.5, letter = .62

/** Type is as large as the longest line and the number of lines allow. */
function layout({ code }, box) {
  const lines = code.split('\n'), longest = Math.max(24, ...lines.map(line => line.length))
  const size = Math.min(54, box.height / lines.length / leading, box.width / (longest + gutter) / letter)
  const height = size * leading
  return { lines, size, height, top: box.y + Math.max(0, box.height - height * lines.length) * .3 }
}

export const areas = (context, card, box) => {
  const { lines, height, top } = layout(card, box)
  return lines.map((_, i) => ({ x: box.x - 20, y: top + i * height, width: box.width + 40, height }))
}

export function paint(context, card, box, now) {
  const { lines, size, height, top } = layout(card, box)
  lines.forEach((line, i) => {
    const arrival = now.arrival(i), y = top + i * height + size * 1.1
    if (!arrival) return
    apart(context, () => {
      context.font = mono(size)
      context.textBaseline = 'alphabetic'
      context.globalAlpha = arrival * now.light(i)
      const step = context.measureText('0').width, left = box.x + gutter * step + (1 - arrival) * -40
      context.textAlign = 'right'
      context.fillStyle = soft + '80'
      context.fillText(String(i + 1), box.x + (gutter - 1.2) * step, y)
      context.textAlign = 'left'
      let column = 0
      for (const { text, kind } of tokens(line)) {
        context.fillStyle = colours[kind] ?? ink
        context.fillText(text, left + column * step, y)
        column += text.length
      }
    })
  })
}
