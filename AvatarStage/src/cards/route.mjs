/** The way of a link as many small pieces, so that it can be drawn in part and something can run along it. */
import { MathUtils } from 'three'

const { lerp } = MathUtils
const pieces = 20, radius = 26

/** A curve that begins and ends along the main direction. along is the index of that direction. */
function bend(from, to, along) {
  return Array.from({ length: pieces }, (_, i) => {
    const t = (i + 1) / pieces, middle = (from[along] + to[along]) / 2, ease = 3 * t * t * (1 - t) + t ** 3
    const point = []
    point[along] = (1 - t) ** 3 * from[along] + 3 * t * (1 - t) * middle + t ** 3 * to[along]
    point[1 - along] = lerp(from[1 - along], to[1 - along], ease)
    return point
  })
}

/** stops are the places between which the way bends. Every second part passes a box and is straight. */
export function route(stops, along) {
  const points = [stops[0]]
  for (let i = 1; i < stops.length; i++) points.push(...i % 2 ? bend(stops[i - 1], stops[i], along) : [stops[i]])
  return wayOf(points)
}

/** A way with level and upright parts and round corners. */
export function corners(stops) {
  const towards = (from, to, distance) => {
    const length = Math.hypot(to[0] - from[0], to[1] - from[1]), share = length ? Math.min(distance / length, .5) : 0
    return [lerp(from[0], to[0], share), lerp(from[1], to[1], share)]
  }
  return wayOf(stops.flatMap((stop, i) => {
    if (!i || i === stops.length - 1) return [stop]
    const from = towards(stop, stops[i - 1], radius), to = towards(stop, stops[i + 1], radius)
    return Array.from({ length: 7 }, (_, k) => [0, 1].map(axis => lerp(lerp(from[axis], stop[axis], k / 6), lerp(stop[axis], to[axis], k / 6), k / 6)))
  }))
}

function wayOf(points) {
  const lengths = [0]
  for (let i = 1; i < points.length; i++) lengths.push(lengths[i - 1] + Math.hypot(points[i][0] - points[i - 1][0], points[i][1] - points[i - 1][1]))
  const length = lengths.at(-1)

  /** The place and direction after a part of the way. */
  function at(way) {
    const i = Math.max(1, lengths.findIndex(end => end >= Math.min(way, length))), share = (way - lengths[i - 1]) / (lengths[i] - lengths[i - 1] || 1)
    const [from, to] = [points[i - 1], points[i]]
    return { point: [0, 1].map(axis => lerp(from[axis], to[axis], share)), angle: Math.atan2(to[1] - from[1], to[0] - from[0]) }
  }
  const until = way => [...points.filter((_, i) => lengths[i] < way), at(way).point]
  return { length, at, until }
}
