/** Short legs with soft shoes. The stride swings them, a standing figure keeps both soles flat. */
import { CapsuleGeometry, MathUtils } from 'three'
import { joint, oval, part } from '../shape.mjs'

const { degToRad } = MathUtils
const thigh = .15, shin = .145
const widest = 27
export const hipHeight = .388

/** How far the hips sink so that the stretched standing leg keeps touching the floor. */
export const sink = ({ phase, stride }) =>
  (thigh + shin) * (1 - Math.cos(degToRad(widest * stride * Math.sin(phase))))

function shoe(ankle, side, material) {
  const foot = joint(ankle, 'Foot')
  foot.rotation.y = side * .2
  oval(foot, 'Shoe', material.shoe, [0, -.034, .038], [.061, .05, .1])
  oval(foot, 'Toe', material.sole, [0, -.05, .086], [.0515, .032, .0555])
  oval(foot, 'Sole', material.sole, [0, -.073, .038], [.063, .02, .103])
  oval(foot, 'Shoe collar', material.shoe, [0, .002, -.008], [.052, .03, .052])
}

function leg(hips, side, material) {
  const hip = joint(hips, 'Hip', [side * .073, 0, 0])
  part(hip, 'Thigh', new CapsuleGeometry(.0655, thigh, 10, 28).translate(0, -thigh / 2, 0), material.trousers)
  const knee = joint(hip, 'Knee', [0, -thigh, 0])
  part(knee, 'Shin', new CapsuleGeometry(.0645, shin - .045, 10, 28).translate(0, -(shin - .045) / 2, 0), material.trousers)
  const ankle = joint(knee, 'Ankle', [0, -shin, 0])
  shoe(ankle, side, material)
  return { hip, knee, ankle, offset: side < 0 ? Math.PI : 0 }
}

/** Lift the swinging foot by bending the knee and keep the sole parallel to the floor. */
export function legs(hips, material) {
  const pair = [-1, 1].map(side => leg(hips, side, material))
  return ({ phase, stride }) => {
    for (const { hip, knee, ankle, offset } of pair) {
      const swing = widest * stride * Math.sin(phase + offset)
      const lift = 50 * stride * Math.max(0, Math.cos(phase + offset))
      hip.rotation.x = -degToRad(swing + lift * .35)
      knee.rotation.x = degToRad(lift)
      ankle.rotation.x = degToRad(swing - lift * .65)
    }
  }
}
