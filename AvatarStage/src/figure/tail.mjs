/** A soft tail that is rebuilt along its own curve, so the fin bends without folds. */
import { CatmullRomCurve3, MathUtils, Vector3 } from 'three'
import { grid, part } from '../shape.mjs'

const rings = 30, sides = 18
const { degToRad } = MathUtils
const length = .56
const radius = t => .073 * (1 - t) ** .82 + .004
const fin = t => .05 * Math.sin(Math.PI * Math.min(1, .08 + t)) ** .8 * MathUtils.smoothstep(t, .04, .35)

/** The tail leaves the jacket downwards and levels out towards the tip. */
function spine(sway, lift) {
  const points = []
  const at = new Vector3(0, .03, -.075)
  for (let i = 0; i <= 5; i++) {
    points.push(at.clone())
    const pitch = degToRad(-56 + 15 * i + lift * i / 5), yaw = degToRad(16 * i + sway * i / 5)
    at.add(new Vector3(Math.sin(yaw) * Math.cos(pitch), Math.sin(pitch), -Math.cos(yaw) * Math.cos(pitch))
      .multiplyScalar(length / 5))
  }
  return new CatmullRomCurve3(points)
}

export function tail(hips, material) {
  const body = part(hips, 'Tail', grid(sides, rings, () => [0, 0, 0]), material.skin)
  const blade = part(hips, 'Tail fin', grid(2, rings, () => [0, 0, 0]), material.fin)
  for (const mesh of [body, blade]) mesh.frustumCulled = false
  const center = new Vector3(), along = new Vector3(), side = new Vector3(), over = new Vector3()
  const up = new Vector3(0, 1, 0)

  return ([sway, lift]) => {
    const curve = spine(sway, lift)
    for (let j = 0; j <= rings; j++) {
      const t = j / rings
      curve.getPoint(t, center)
      curve.getTangent(t, along)
      side.crossVectors(up, along).normalize()
      over.crossVectors(along, side).normalize()
      for (let i = 0; i <= sides; i++) {
        const angle = -2 * Math.PI * i / sides
        const across = .82 * radius(t) * Math.cos(angle), above = radius(t) * Math.sin(angle)
        body.geometry.attributes.position.setXYZ(j * (sides + 1) + i,
          center.x + side.x * across + over.x * above, center.y + side.y * across + over.y * above,
          center.z + side.z * across + over.z * above)
      }
      for (const [i, reach] of [radius(t) + fin(t), 0, -radius(t) - .4 * fin(t)].entries()) {
        blade.geometry.attributes.position.setXYZ(j * 3 + i,
          center.x + over.x * reach, center.y + over.y * reach, center.z + over.z * reach)
      }
    }
    for (const { geometry } of [body, blade]) {
      geometry.attributes.position.needsUpdate = true
      geometry.computeVertexNormals()
    }
  }
}
