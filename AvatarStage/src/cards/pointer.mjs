import { apart } from './style.mjs'

/** A triangle that points up with way 1 and down with way -1. x and y are its middle. */
export function pointer(context, way, { x, y, half, colour }) {
  context.fillStyle = colour
  context.beginPath()
  context.moveTo(x, y - way * half)
  context.lineTo(x + half, y + way * half)
  context.lineTo(x - half, y + way * half)
  context.fill()
}

/** The tip of a line that ends at this point. */
export function arrow(context, { point: [x, y], angle }, size) {
  apart(context, () => {
    context.translate(x, y)
    context.rotate(angle)
    context.beginPath()
    context.moveTo(size * .45, 0)
    context.lineTo(-size, size * .62)
    context.lineTo(-size, -size * .62)
    context.fill()
  })
}
