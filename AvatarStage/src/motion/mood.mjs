/** Lasting moods. Each one is an offset for the pose, so gestures and words keep playing on top of it. */
import { MathUtils } from 'three'
import { add, blend, rest, scaled } from './pose.mjs'

const fading = .8
const none = scaled(rest, 0)

export const moods = {
  happy: { mouth: [.14, .06, .35], lids: [.16, 6], head: [-3, 0, 0], gills: [9, .5], tail: [0, 14] },
  curious: { mouth: [0, -.12, -.1], lids: [-.06, 0], head: [-1, 0, 9], spine: [5, 0, 0], gills: [7, .4], tail: [8, 6] },
  serious: { mouth: [0, -.12, -.75], lids: [.2, 14], head: [3, 0, 0], gills: [-5, -.2] },
  sad: { mouth: [0, -.25, -1.35], lids: [.26, -14], head: [10, 0, 3], spine: [5, 0, 0], gills: [-18, -.5], tail: [0, -12] },
  sleepy: { mouth: [0, -.2, -.35], lids: [.52, 0], head: [9, 0, 6], spine: [4, 0, 1], gills: [-13, -.4], tail: [0, -8] },
}

/** Fade from whatever is visible to the requested mood. One from before the first state is there at once. */
export function temper() {
  let name, target = none, before = none, started = -Infinity

  const at = time => blend(before, target, MathUtils.smoothstep(time - started, 0, fading))

  function set(next = 'neutral', time) {
    if (next === name) return
    if (name !== undefined) [before, started] = [at(time), time]
    name = next
    target = add(none, moods[next] ?? {})
  }
  return { set, at }
}
