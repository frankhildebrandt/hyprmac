/** Where the display stands and which part of the slide it shows. Units are metres. */
import { MathUtils, Vector3 } from 'three'

const { clamp, lerp } = MathUtils
/** The glass reaches this far beyond the slide. */
export const border = .075

/**
 * The largest width and height, beside the figure and above it in windows narrower than tall. The large
 * one is a wall for a talk.
 */
const sizes = {
  normal: { tall: .97, beside: 2.3, above: 1.7, height: 1.3, bottom: .35, middle: .92, back: -.25 },
  large: { tall: 1.12, beside: 4.6, above: 2.9, height: 2.6, bottom: .42, middle: 0, back: -.9 },
}

/** Beside the figure, in a tall window above it. The result is relative to the figure's mark. */
export function place(aspect, ratio, side, figureHeight, name = 'normal') {
  const size = sizes[name]
  const sign = side === 'left' ? -1 : 1
  const above = aspect < size.tall
  const width = Math.min(above ? size.above : size.beside, ratio * size.height)
  const height = width / ratio
  const reach = .28 * figureHeight + .2
  const center = above
    ? new Vector3(0, figureHeight + .34 + height / 2, -.1)
    : new Vector3(sign * (reach + width / 2), Math.max(size.middle * figureHeight, size.bottom + height / 2), size.back)
  return { center, width, height, sign, above, yaw: above ? 0 : -sign * .072 }
}

/** The shape of a picture. */
export const ratioOf = ({ image }) => image.width / image.height

export const between = (a, b, t) => ({
  ...b, center: a.center.clone().lerp(b.center, t),
  width: lerp(a.width, b.width, t), height: lerp(a.height, b.height, t),
})

/** The visible square share of a slide, measured from its top left. */
export function viewOf(point, zoom) {
  const size = 1 / zoom
  const start = value => clamp((value ?? .5) - size / 2, 0, 1 - size)
  return { x: start(point?.x), y: start(point?.y), size }
}

/** Zoom at an even rate and keep the view inside the slide. */
export function glide(from, to, t) {
  const size = from.size * (to.size / from.size) ** t
  const start = key => clamp(lerp(from[key], to[key], t) + (lerp(from.size, to.size, t) - size) / 2, 0, 1 - size)
  return { x: start('x'), y: start('y'), size }
}

/** A point of the slide in the coordinates of the glass. */
export const onGlass = (point, view) => ({ x: (point.x - view.x) / view.size, y: (point.y - view.y) / view.size })
