/** A triangle that points up with way 1 and down with way -1. x and y are its middle. */
export function pointer(context, way, { x, y, half, colour }) {
  context.fillStyle = colour
  context.beginPath()
  context.moveTo(x, y - way * half)
  context.lineTo(x + half, y + way * half)
  context.lineTo(x - half, y + way * half)
  context.fill()
}
