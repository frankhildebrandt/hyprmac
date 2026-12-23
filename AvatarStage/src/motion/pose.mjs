/**
 * Pose channels, blended as plain numbers. Angles are in degrees.
 * arm: forward, outward, twist, elbow. hand: curl, spread, wrist bend, twist.
 * mouth: open, width, smile. lids: closed, tilt. gills: lift, flare. tail: sway, lift. The words of a speech also bring
 * visemes, the weights of the mouth shapes for faces that have them.
 */
import { MathUtils } from 'three'

const { lerp, smoothstep } = MathUtils

export const rest = {
  hips: [0, 0, 0], spine: [0, 0, 0], head: [0, 0, 0],
  armL: [4, 13, 8, 22], armR: [4, 13, 8, 22],
  handL: [24, 4, 0, 72], handR: [24, 4, 0, 72],
  mouth: [0, 1, .7], lids: [.06, 0], gills: [0, 0], tail: [0, 0],
}

export const pose = changes => ({ ...rest, ...changes })

const combine = (a, b, mix) =>
  Object.fromEntries(Object.keys(rest).map(name => [name, a[name].map((v, i) => mix(v, b[name]?.[i] ?? 0))]))

export const blend = (a, b, t) => combine(a, b, (v, w) => lerp(v, w, t))
export const add = (a, offset) => combine(a, offset, (v, w) => v + w)

/** Ease from one authored beat to the next. */
export function sample(beats, t) {
  const next = beats.findIndex(([time]) => time > t)
  if (next < 0) return beats.at(-1)[1]
  if (next === 0) return beats[0][1]
  const [start, a] = beats[next - 1], [end, b] = beats[next]
  return blend(a, b, smoothstep(t, start, end))
}
