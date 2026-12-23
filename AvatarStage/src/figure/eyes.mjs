/** Glossy eyes with a movable upper lid. A fully closed lid covers the whole front. */
import { MathUtils, SphereGeometry } from 'three'
import { joint, oval, part } from '../shape.mjs'
import { front } from './head.mjs'

const { degToRad, lerp } = MathUtils
const radius = .049
const x = .152, y = .034

export function eyes(skull, material) {
  const lids = [-1, 1].map(side => {
    const eye = joint(skull, 'Eye', [side * x, y, front(x, y) - .021])
    eye.rotation.set(-.08, side * .42, 0)
    oval(eye, 'Eyeball', material.eye, [0, 0, 0], [radius, radius * 1.1, radius])
    oval(eye, 'Glint', material.glint, [-side * .007 - .006, .017, radius - .0065], [.0118, .0135, .005], 16)
    oval(eye, 'Glint', material.glint, [.014, -.019, radius - .0065], [.0052, .0058, .003], 12)
    const lid = joint(eye, 'Lid')
    part(lid, 'Lid', new SphereGeometry(radius * 1.13, 32, 16, 0, 2 * Math.PI, 0, Math.PI / 2), material.skin)
    lid.scale.y = 1.06
    return { lid, side }
  })

  return ([closed, tilt]) => {
    for (const { lid, side } of lids) {
      lid.rotation.x = degToRad(lerp(-66, 82, MathUtils.clamp(closed, 0, 1)))
      lid.rotation.z = side * degToRad(tilt - 10)
    }
  }
}
