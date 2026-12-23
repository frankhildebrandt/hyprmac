/** Short legs with soft shoes. The stride swings them, a standing figure keeps both soles flat where they are. */
import { CapsuleGeometry, MathUtils } from 'three'
import { joint, oval, part } from '../shape.mjs'

const { degToRad, lerp } = MathUtils
const thigh = .15, shin = .145
const widest = 27
/** Thighs forward and shins down, with feet that dangle one after the other. */
const seated = { hip: -86, knee: 80, ankle: 8, spread: 5, dangle: 13 }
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
  return { hip, knee, ankle, side, offset: side < 0 ? Math.PI : 0 }
}

/** Bend a standing leg so that its ankle stays in place although the hips have moved. A jump stretches it. */
function planted([x, y, z]) {
  const down = thigh + shin + Math.min(0, y), reach = Math.hypot(x, down, z)
  const distance = Math.min(reach, thigh + shin - 1e-6)
  const inner = Math.acos((thigh ** 2 + distance ** 2 - shin ** 2) / (2 * thigh * distance))
  const bend = Math.PI - Math.acos((thigh ** 2 + shin ** 2 - distance ** 2) / (2 * thigh * shin))
  return { forward: inner - Math.asin(z / reach), bend, sideways: Math.atan2(-x, down) }
}

/** Lift the swinging foot by bending the knee and keep the sole parallel to the floor. */
export function legs(hips, material) {
  const pair = [-1, 1].map(side => leg(hips, side, material))
  return ({ phase, stride, sit = 0 }, shift) => {
    const stand = planted(shift.map(value => value * (1 - stride)))
    for (const { hip, knee, ankle, side, offset } of pair) {
      const swing = widest * stride * Math.sin(phase + offset)
      const lift = 50 * stride * Math.max(0, Math.cos(phase + offset))
      hip.rotation.set(-degToRad(swing + lift * .35) - stand.forward, 0, stand.sideways)
      knee.rotation.x = degToRad(lift) + stand.bend
      ankle.rotation.set(degToRad(swing - lift * .65) + stand.forward - stand.bend, 0, -stand.sideways)
      if (!sit) continue
      const dangle = seated.dangle * Math.sin(phase + offset)
      hip.rotation.x = lerp(hip.rotation.x, degToRad(seated.hip), sit)
      hip.rotation.z = lerp(hip.rotation.z, degToRad(side * seated.spread), sit)
      knee.rotation.x = lerp(knee.rotation.x, degToRad(seated.knee + dangle), sit)
      ankle.rotation.x = lerp(ankle.rotation.x, degToRad(seated.ankle), sit)
    }
  }
}
