import { CapsuleGeometry, MathUtils, TorusGeometry } from 'three'
import { joint, part } from '../shape.mjs'
import { hand } from './hand.mjs'

const { degToRad } = MathUtils
const upper = .172, lower = .15

export function arm(chest, side, material) {
  const shoulder = joint(chest, 'Shoulder', [side * .149, .148, -.004])
  shoulder.rotation.order = 'XZY'
  part(shoulder, 'Sleeve', new CapsuleGeometry(.0535, upper, 10, 28).translate(0, -upper / 2, 0), material.jacket)
  const elbow = joint(shoulder, 'Elbow', [0, -upper, 0])
  part(elbow, 'Forearm', new CapsuleGeometry(.0535, lower - .03, 10, 28).translate(0, -(lower - .03) / 2, 0), material.jacket)
  part(elbow, 'Cuff', new TorusGeometry(.0375, .0135, 12, 32).rotateX(Math.PI / 2), material.lining, [0, -lower - .016, 0])
  const wrist = joint(elbow, 'Wrist', [0, -lower - .02, 0])
  const grip = hand(wrist, side, material)

  return ([forward, out, twist, flex], fingers) => {
    shoulder.rotation.set(-degToRad(forward), degToRad(twist) * side, degToRad(out) * side)
    elbow.rotation.x = -degToRad(MathUtils.clamp(flex, 0, 145))
    grip(fingers)
  }
}
