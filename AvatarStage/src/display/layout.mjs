/** Where the display stands and which part of the slide it shows. Units are metres. */
import { MathUtils, Vector3 } from 'three'

const { clamp, lerp, smoothstep } = MathUtils
/** The glass reaches this far beyond the slide. */
export const border = .075
/** The space between the furniture of a figure and the slide. StageLayout.swift knows it too. */
const clear = .1

/**
 * The largest width and height, beside the figure and above it in windows narrower than tall. The large
 * one is a wall for a talk. In the cinema the slide counts and the figure stands small in front of its edge.
 * Display.space in StageLayout.swift keeps props out of these places.
 */
export const sizes = {
  normal: { tall: .97, beside: 2.3, above: 1.7, height: 1.3, bottom: .35, middle: .92, back: -.25 },
  large: { tall: 1.12, beside: 4.6, above: 2.9, height: 2.6, bottom: .42, middle: 0, back: -.9 },
  cinema: { tall: 1.12, beside: 8, above: 4, height: 4.5, bottom: .3, middle: 0, back: -1.6, overlap: .68, margin: 1.04 },
}

/**
 * Beside the figure, in a tall window above it. There it takes no more than the width that the camera can see in the
 * room. The result is relative to the figure's mark. A figure with furniture reaches further than its arms.
 */
export function place(aspect, ratio, side, { height: figureHeight, reach: figureReach = 0 }, name = 'normal', sight = Infinity) {
  const size = sizes[name]
  const sign = side === 'left' ? -1 : 1
  const above = aspect < size.tall, margin = size.margin ?? 1.14
  const width = Math.min(above ? Math.min(size.above, sight / margin - 2 * border) : size.beside, ratio * size.height)
  const height = width / ratio
  const reach = Math.max(.28 * figureHeight + .2, figureReach + clear) - (size.overlap ?? 0)
  const center = above
    ? new Vector3(0, figureHeight + .34 + height / 2, -.1)
    : new Vector3(sign * (reach + width / 2), Math.max(size.middle * figureHeight, size.bottom + height / 2), size.back)
  return { center, width, height, sign, above, lift: Number(above), margin, yaw: above ? 0 : -sign * .072 }
}

const names = Object.keys(sizes)
export const stepOf = name => Math.max(0, names.indexOf(name))

/** The place between two neighbouring sizes, for a display that grows or shrinks. */
export function placeAt(step, aspect, ratio, side, figure, sight) {
  const [from, to] = [Math.floor(step), Math.ceil(step)].map(i => place(aspect, ratio, side, figure, names[i], sight))
  return between(from, to, step % 1)
}

/** The shape of a picture. */
export const ratioOf = ({ image }) => image.width / image.height

/** Lift the glass and projector before crossing the head, also on the reverse path. */
export function between(a, b, t) {
  const change = a.above !== b.above
  const side = !change ? t : b.above ? smoothstep(t, .28, 1) : smoothstep(t, 0, .72)
  const rise = !change ? t : b.above ? smoothstep(t, 0, .72) : smoothstep(t, .28, 1)
  const height = lerp(a.height, b.height, t)
  const center = a.center.clone().lerp(b.center, side)
  center.y = lerp(a.center.y - a.height / 2, b.center.y - b.height / 2, rise) + height / 2
  return {
    ...b, center, height, lift: lerp(a.lift, b.lift, rise), yaw: lerp(a.yaw, b.yaw, side),
    width: lerp(a.width, b.width, t), margin: lerp(a.margin, b.margin, t),
  }
}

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
