/** The logo and the line of a company. They belong to the slide and do not move with its content. */
import { font, footer, logo, margin, soft, width } from './style.mjs'

/** The strip below the content, and the place above the title of an opening slide. */
const strip = { middle: 1035, high: 50, wide: 320 }, large = { y: 96, high: 120, wide: 560 }
const footerSize = 26

const scaled = ({ high, wide }) => {
  const scale = Math.min(high / logo.height, wide / logo.width)
  return [logo.width * scale, logo.height * scale]
}

/** top is where the content of the slide begins. isFull tells that a picture fills the right side. */
export function signature(context, { isOpening, top, isFull }) {
  const isLarge = isOpening && logo && top > large.y + large.high + 40
  if (isLarge) context.drawImage(logo, margin, large.y, ...scaled(large))
  else if (logo) {
    const [wide, high] = scaled(strip)
    context.drawImage(logo, isFull ? margin : width - margin - wide, strip.middle - high / 2, wide, high)
  }
  if (!footer || isFull && logo && !isLarge) return
  Object.assign(context, { globalAlpha: 1, fillStyle: soft, font: font(footerSize), textAlign: 'left', textBaseline: 'middle' })
  context.fillText(footer, margin, strip.middle, width - 2 * margin - strip.wide)
}
