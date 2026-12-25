/** A curved desk that hides where the picture of a person ends. */
import { CylinderGeometry, DoubleSide, ExtrudeGeometry, Group, MeshStandardMaterial, Shape } from 'three'
import { part } from '../shape.mjs'

const height = .62, radius = 1.2, front = .28
/** Half of the angle that the desk takes from its circle. */
const angle = .62
const overhang = .035, depth = .26, thickness = .03
/** Half the width of the whole desk. The light along its edge reaches furthest. */
const rim = radius + overhang + .002
export const reach = rim * Math.sin(angle)

export function desk() {
  const root = new Group()
  root.name = 'Desk'
  const body = new MeshStandardMaterial({ color: '#16212f', roughness: .38, metalness: .55, side: DoubleSide })
  const top = new MeshStandardMaterial({ color: '#0d1520', roughness: .2, metalness: .6 })
  const glow = new MeshStandardMaterial({ color: '#0a2a30', emissive: '#46d6ff', emissiveIntensity: 2.2 })
  const middle = front - radius

  function band(name, size, tall, y, material) {
    part(root, name, new CylinderGeometry(size, size, tall, 64, 1, true, -angle, 2 * angle), material, [0, y, middle])
  }
  const plate = new Shape(), down = -Math.PI / 2
  plate.absarc(0, 0, radius + overhang, down - angle, down + angle, false)
  plate.absarc(0, 0, radius - depth, down + angle, down - angle, true)
  band('Panel', radius, height, height / 2, body)
  part(root, 'Top', new ExtrudeGeometry(plate, { depth: thickness, bevelEnabled: false, curveSegments: 64 }).rotateX(down), top, [0, height, middle])
  band('Edge light', rim, .008, height + .004, glow)
  for (const y of [.1, .36]) band('Light', radius + .004, .007, y, glow)
  return root
}
