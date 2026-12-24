/** Lines that are drawn from left to right. Points are pairs of x and y. */
import { glowing, ink } from './style.mjs'

/** The points up to a share of the way, the last one between two values. */
export function trail(points, share) {
  const way = share * (points.length - 1), full = Math.floor(way), rest = way - full
  const shown = points.slice(0, full + 1), next = points[full + 1]
  if (next && rest) shown.push([0, 1].map(axis => points[full][axis] + (next[axis] - points[full][axis]) * rest))
  return shown
}

/** How much of a line is visible while its points arrive one after the other. */
export const progressOf = (count, now) =>
  Array.from({ length: count }, (_, i) => i ? now.arrival(i) : 0).reduce((sum, arrival) => sum + arrival, 0) / Math.max(1, count - 1)

function trace(context, points) {
  context.beginPath()
  points.forEach(([x, y], i) => i ? context.lineTo(x, y) : context.moveTo(x, y))
}

export function stroke(context, points, colour, width = 11) {
  glowing(context, colour, 30, faint => {
    trace(context, points)
    Object.assign(context, { strokeStyle: faint(colour), lineWidth: width, lineJoin: 'round', lineCap: 'round' })
    context.stroke()
  })
}

/** The area between a line and another one below it. */
export function band(context, upper, lower, paintwork) {
  trace(context, [...upper, ...lower.toReversed()])
  context.fillStyle = paintwork
  context.fill()
}

export function dot(context, [x, y], radius, light, colour) {
  if (!radius) return
  glowing(context, colour, 30, faint => {
    context.fillStyle = faint(ink, light)
    context.beginPath()
    context.arc(x, y, radius, 0, 7)
    context.fill()
  })
}
