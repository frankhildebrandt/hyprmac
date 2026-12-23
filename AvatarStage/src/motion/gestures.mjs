/** Authored gestures. Each beat is a complete pose, and both ends match the resting pose. */
import { MathUtils } from 'three'
import { pose, rest, sample } from './pose.mjs'

const { smoothstep } = MathUtils

const hello = twist => pose({
  armR: [12, 74, twist, 112], handR: [2, 9, -6, 84], head: [-3, -4, -7], spine: [0, 0, -3],
  mouth: [.42, 1.04, 1], lids: [.06, 0], gills: [11, .6], tail: [14, 8],
})
const nodding = pitch => pose({ head: [pitch, 0, 0], mouth: [0, 1, .85], gills: [pitch * -.4, .1] })
const shaking = yaw => pose({ head: [4, yaw, 0], mouth: [0, .82, -.35], lids: [.3, -9], gills: [-9, -.3] })
const showing = pose({
  armL: [30, 62, 42, 30], handL: [6, 10, -12, -10], head: [0, 19, 3], spine: [0, 9, 0],
  mouth: [.22, 1, .8], gills: [6, .3], tail: [-9, 0],
})
const wondering = pose({
  armR: [62, -6, -24, 118], handR: [52, 0, 12, 0], armL: [38, -4, -52, 84], handL: [38, 0, 0, 0],
  head: [-7, 11, 9], spine: [-2, 4, 0], mouth: [0, .66, -.1], lids: [.34, 7], gills: [-4, -.2],
})
const cheering = (lift, open) => pose({
  hips: [0, lift, 0], armR: [10, 128, 60, 34], armL: [10, 128, 60, 34],
  handR: [4, 14, 0, 80], handL: [4, 14, 0, 80], head: [-9, 0, 0],
  mouth: [open, 1.08, 1], lids: [.38, 0], gills: [20, 1], tail: [0, 26],
})
const bowing = pose({
  spine: [30, 0, 0], head: [-3, 0, 0], armR: [38, -14, -58, 82], handR: [16, 0, 0, 0],
  armL: [-14, 20, 0, 18], mouth: [0, 1, .7], lids: [.72, 0], gills: [-14, 0], tail: [0, 18],
})

const opening = wide => pose({
  armR: [26, 34 + wide, 20, 46], armL: [26, 34 + wide, 20, 46], handR: [2, 12, -10, -50], handL: [2, 12, -10, -50],
  spine: [-3, 0, 0], head: [-5, 0, 0], mouth: [.34, 1.08, 1], gills: [12, .7], tail: [0, 14],
})
const clapping = apart => pose({
  armR: [52, 7 + apart, -34, 74], armL: [52, 7 + apart, -34, 74], handR: [2, 1, 0, 84], handL: [2, 1, 0, 84],
  head: [-4, 0, 4], mouth: [.36, 1.08, 1], lids: [.24, 0], gills: [10 + apart / 3, .6], tail: [0, 16],
})
const shrugging = pose({
  hips: [0, -.012, 0], armR: [16, 26, 34, 84], armL: [16, 26, 34, 84], handR: [0, 12, -30, -70], handL: [0, 12, -30, -70],
  head: [-2, 0, 13], mouth: [0, .8, -.5], lids: [.02, -8], gills: [10, .2],
})
const crouching = pose({ hips: [0, -.045, 0], spine: [8, 0, 0], head: [-4, 0, 0], armR: [8, 24, 8, 50], armL: [8, 24, 8, 50] })
const startled = lift => pose({
  hips: [0, lift, 0], spine: [-7, 0, 0], head: [-6, 0, 0], armR: [34, 48, 10, 104], armL: [34, 48, 10, 104],
  handR: [0, 16, -12, 40], handL: [0, 16, -12, 40], mouth: [.75, .62, .2], lids: [-.06, 0], gills: [24, 1], tail: [0, 30],
})

export const gestures = {
  wave: [[0, rest], [.45, hello(62)], [.72, hello(98)], [.99, hello(62)], [1.26, hello(98)], [1.53, hello(66)], [1.85, hello(80)], [2.5, rest]],
  nod: [[0, rest], [.24, nodding(15)], [.48, nodding(-3)], [.74, nodding(12)], [1.2, rest]],
  shake: [[0, rest], [.26, shaking(17)], [.58, shaking(-17)], [.9, shaking(12)], [1.35, rest]],
  present: [[0, rest], [.6, showing], [2.4, showing], [3.1, rest]],
  think: [[0, rest], [.7, wondering], [2.9, wondering], [3.6, rest]],
  cheer: [[0, rest], [.24, cheering(-.03, .3)], [.46, cheering(.085, .8)], [.7, cheering(-.02, .7)], [.94, cheering(.07, .8)], [1.18, cheering(0, .6)], [1.6, cheering(0, .5)], [2.2, rest]],
  bow: [[0, rest], [.7, bowing], [1.35, bowing], [2.1, rest]],
  welcome: [[0, rest], [.6, opening(18)], [1.1, opening(26)], [2.1, opening(22)], [2.9, rest]],
  clap: [[0, rest], [.35, clapping(20)], ...[0, 1, 2, 3, 4].flatMap(n => [[.5 + n * .32, clapping(0)], [.66 + n * .32, clapping(18)]]), [2.5, rest]],
  shrug: [[0, rest], [.4, shrugging], [1.35, shrugging], [1.9, rest]],
  surprise: [[0, rest], [.14, crouching], [.32, startled(.06)], [.5, startled(0)], [1.5, startled(0)], [2.2, rest]],
}

/** How much a gesture needs the arms, from 0 to 1. */
export function effort(name, seconds) {
  const end = gestures[name]?.at(-1)[0] ?? 0
  if (seconds < 0 || seconds >= end) return 0
  return smoothstep(seconds, 0, .3) * (1 - smoothstep(seconds, end - .5, end))
}

/** The pose at a time after the start, or undefined when the gesture is over. */
export function gestureAt(name, seconds) {
  const beats = gestures[name]
  if (!beats || seconds < 0 || seconds >= beats.at(-1)[0]) return undefined
  return sample(beats, seconds)
}
