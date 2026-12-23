/** Quiet life between the gestures. The same time always gives the same offsets. */
import { MathUtils } from 'three'

const { smoothstep } = MathUtils
const wave = (t, period, shift = 0) => Math.sin(2 * Math.PI * (t / period + shift))

/** Blink once in each irregular window. */
function blink(t) {
  const span = 3.7
  const index = Math.floor(t / span)
  const start = .5 + 2.4 * MathUtils.euclideanModulo(Math.sin(index * 91.7) * 43.7, 1)
  const d = t - index * span - start
  return smoothstep(d, 0, .07) * (1 - smoothstep(d, .1, .24))
}

export function idle(t) {
  const breath = wave(t, 4.1)
  return {
    hips: [.004 * wave(t, 9.3), .0025 * breath, 0],
    spine: [.8 * breath, 1.1 * wave(t, 11.7, .2), .7 * wave(t, 9.3)],
    head: [1.3 * wave(t, 7.9, .4), 3.2 * wave(t, 13.1), 1.7 * wave(t, 10.3, .1)],
    armL: [1.4 * wave(t, 4.1, -.12), .8 * breath, 0, 1.5 * wave(t, 8.7)],
    armR: [1.4 * wave(t, 4.1, -.16), .8 * breath, 0, 1.5 * wave(t, 7.7)],
    handL: [3 * wave(t, 6.1), 0, 0, 0], handR: [3 * wave(t, 6.7), 0, 0, 0],
    mouth: [0, 0, 0], lids: [blink(t), 0],
    gills: [2 * wave(t, 6.3), 0], tail: [9 * wave(t, 5.3), 3 * wave(t, 7.1)],
  }
}
