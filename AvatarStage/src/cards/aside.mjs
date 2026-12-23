/** A picture or a QR code at the right side of a card. The other parts keep clear of it. */
import { MathUtils } from 'three'
import { apart, glowing, height, margin, width } from './style.mjs'

const { clamp, lerp } = MathUtils
const distance = 90, tile = 620

/** The address of the picture that a card needs. The app draws the QR code. */
export const sourceOf = ({ picture, qr }) => qr ? '/qr?text=' + encodeURIComponent(qr) : picture

/** Where the picture stands. Tall ones fill the side, wide ones stay whole. A lone QR code takes the middle. */
export function aside({ picture, qr, image, ...rest }) {
  if (qr) {
    const isAlone = !Object.keys(rest).some(name => !['accent', 'label'].includes(name)), size = isAlone ? 800 : tile
    const left = isAlone ? (width - size) / 2 : width - margin - size
    return { left: isAlone ? width : left - 40, x: left, y: (height - size) / 2, width: size, height: size }
  }
  if (!picture || !image) return undefined
  const shape = image.width / image.height
  if (shape < 1.1) {
    const wide = clamp(height * shape, 640, 940)
    return { left: width - wide, x: width - wide, y: 0, width: wide, height, isFull: true }
  }
  const wide = 900, high = wide / shape
  return { left: width - 60 - wide, x: width - 60 - wide, y: (height - high) / 2, width: wide, height: high }
}

/** How much room the other parts have. */
export const roomBeside = card => (aside(card)?.left ?? width - margin + distance) - distance - margin

/** The middle of the picture fills the place and settles slowly. */
function cover(context, image, { x, y, width, height }, zoom) {
  const scale = Math.max(width / image.width, height / image.height) * zoom
  const [w, h] = [width / scale, height / scale]
  context.drawImage(image, (image.width - w) / 2, (image.height - h) / 2, w, h, x, y, width, height)
}

export function paint(context, card, now) {
  const place = aside(card)
  if (!place || !card.image) return
  /** The white tile of a QR code waits until the slide before it has faded. */
  const progress = now.enter(card.qr ? 4 : 1), { x, y, width, height } = place, radius = place.isFull ? 0 : 28
  apart(context, () => {
    context.globalAlpha = progress
    context.translate((1 - progress) * 70, 0)
    const outline = (inset = 0) => {
      context.beginPath()
      context.roundRect(x - inset, y - inset, width + 2 * inset, height + 2 * inset, radius)
    }
    if (card.qr) glowing(context, card.accent, 50, faint => {
      context.fillStyle = faint('#ffffff')
      outline()
      context.fill()
    })
    context.imageSmoothingEnabled = !card.qr
    if (card.qr) return context.drawImage(card.image, x + 34, y + 34, width - 68, height - 68)
    outline()
    context.clip()
    cover(context, card.image, place, lerp(1.08, 1, progress))
  })
}
