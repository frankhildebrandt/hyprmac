/** Small moments of a waiting figure. The time alone decides which one comes, so a film repeats them exactly. */
import { MathUtils } from 'three'
import { scaled } from './pose.mjs'

const { smoothstep } = MathUtils
const span = 8.5, longest = 3.4
const hash = n => MathUtils.euclideanModulo(Math.sin(n * 127.1) * 311.7, 1)

const moments = [
  { head: [-3, 22, -3], spine: [0, 6, 0], gills: [3, .1] },
  { head: [-3, -22, 3], spine: [0, -6, 0], gills: [3, .1] },
  { head: [-1, 6, 9], mouth: [0, .04, .25], gills: [7, .4], lids: [-.04, 0] },
  { head: [-12, -7, 2], spine: [-2, 0, 0], mouth: [.1, -.1, .1], gills: [9, .5] },
  { head: [2, -4, -7], mouth: [.12, .05, .35], lids: [.22, 0], tail: [18, 10], gills: [5, .3] },
  { head: [9, 9, 0], spine: [3, 0, 0], armL: [16, -3, -14, 34], handL: [-10, 6, 0, -30] },
]

/** The offset of the current moment. It keeps the middle of its window and is zero at both ends. */
export function moment(t) {
  const index = Math.floor(t / span), chosen = moments[Math.floor(hash(index) * moments.length)]
  const start = .4 + hash(index + .5) * (span - longest - .8), age = t - index * span - start
  const weight = smoothstep(age, 0, .7) * (1 - smoothstep(age, longest - .9, longest))
  return scaled(chosen, weight)
}

/** Which leg carries the weight, from -1 to 1. A shift takes a moment and then rests. */
export function balance(t) {
  const rhythm = 6.7, index = Math.floor(t / rhythm), leg = i => (i % 2 ? 1 : -1) * (.65 + .35 * hash(i + .25))
  return MathUtils.lerp(leg(index - 1), leg(index), smoothstep(t - index * rhythm, 0, 1.5))
}
