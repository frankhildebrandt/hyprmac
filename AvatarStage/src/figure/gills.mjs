/** Three feathery gills per side. They lift with the mood and never quite stand still. */
import { Color, ConeGeometry, MathUtils, Matrix4, Quaternion, Vector3 } from 'three'
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js'
import { joint, part, shade, taper } from '../shape.mjs'

const { degToRad } = MathUtils
const base = new Color('#d9405a'), tip = new Color('#ff9a86')
const up = new Vector3(0, 1, 0)

/** A stalk along +X that curls upwards, with rows of soft filaments. */
function feather(length) {
  const at = t => new Vector3(length * t, length * .3 * t * t, -length * .16 * t * t)
  const stalk = taper([0, .25, .5, .75, 1].map(t => at(t).toArray()), t => .019 * (1 - t) ** .7 + .0045)
  const pieces = [stalk.toNonIndexed()]
  const count = 17
  for (let i = 0; i < count; i++) {
    const t = .16 + .84 * i / (count - 1)
    for (const [side, turn] of [[1, 0], [-1, 0], [.35, 1]]) {
      const size = .064 * Math.sin(Math.PI * (.16 + .74 * t)) * (turn ? .8 : 1)
      const direction = new Vector3(.62, side, turn ? .9 : .12).normalize()
      const cone = new ConeGeometry(.0062, size, 7, 3).translate(0, size / 2, 0)
      cone.applyMatrix4(new Matrix4().compose(at(t), new Quaternion().setFromUnitVectors(up, direction), new Vector3(1, 1, 1)))
      pieces.push(cone.toNonIndexed())
    }
  }
  const shape = mergeGeometries(pieces)
  return shade(shape, ({ x, y }, tone) => {
    const spine = .3 * x * x / length
    tone.copy(base).lerp(tip, MathUtils.clamp(.55 * x / length + 9 * Math.abs(y - spine), 0, 1))
  })
}

const layout = [[.1, 45, .262, -.01], [.045, 14, .292, -.03], [-.022, -17, .235, -.02]]

export function gills(skull, material) {
  const fans = [-1, 1].flatMap(side => layout.map(([y, angle, length, z], order) => {
    const fan = joint(skull, 'Gill', [side * .176, y, z - .03])
    const plume = part(fan, 'Gill', feather(length), material.gill)
    if (side < 0) fan.rotation.y = Math.PI
    if (side < 0) plume.scale.z = -1
    return { fan, side, angle, order }
  }))

  return ([lift, flare], seconds) => {
    for (const { fan, side, angle, order } of fans) {
      const drift = 2.2 * Math.sin(seconds * 1.7 + order * .9 + side * .5)
      fan.rotation.z = degToRad(angle * (1 + .3 * flare) + lift + drift)
      fan.rotation.y = (side < 0 ? Math.PI : 0) + side * degToRad(16 + 1.5 * drift - 8 * flare)
    }
  }
}
