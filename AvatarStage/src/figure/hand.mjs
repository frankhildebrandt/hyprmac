/** Four fingers per hand, like the animal. Each one curls at the knuckle and in the middle. */
import { CapsuleGeometry, MathUtils } from 'three'
import { joint, oval, part } from '../shape.mjs'

const { degToRad } = MathUtils
const fingers = [
  { x: .021, y: -.068, fan: 1, length: .036 },
  { x: 0, y: -.075, fan: 0, length: .04 },
  { x: -.021, y: -.068, fan: -1, length: .034 },
]

function finger(parent, material, { length, radius = .0128 }) {
  const shape = new CapsuleGeometry(radius, length, 6, 14).translate(0, -length / 2, 0)
  part(parent, 'Finger', shape, material.skin)
  const middle = joint(parent, 'Knuckle', [0, -length, 0])
  part(middle, 'Fingertip', new CapsuleGeometry(radius * .93, length * .62, 6, 14).translate(0, -length * .31, 0), material.skin)
  return middle
}

/** Without a twist the palm faces forward. The resting twist turns it towards the body. */
export function hand(wrist, side, material) {
  oval(wrist, 'Palm', material.skin, [0, -.038, 0], [.036, .046, .0225])
  const digits = fingers.map(({ x, y, fan, length }) => {
    const root = joint(wrist, 'Digit', [x * side, y, 0])
    return { root, middle: finger(root, material, { length }), fan }
  })
  const thumb = joint(wrist, 'Thumb', [.026 * side, -.03, .008])
  const thumbTip = finger(thumb, material, { length: .025, radius: .0135 })

  return ([curl, spread, bend, twist]) => {
    wrist.rotation.set(-degToRad(bend), -degToRad(twist) * side, 0)
    for (const { root, middle, fan } of digits) {
      root.rotation.set(-degToRad(curl), 0, degToRad(fan * (5 + spread)) * side)
      middle.rotation.x = -degToRad(curl * 1.1)
    }
    thumb.rotation.set(-degToRad(18 + curl * .4), 0, degToRad(38 + spread - curl * .25) * side)
    thumbTip.rotation.x = -degToRad(curl * .5)
  }
}
