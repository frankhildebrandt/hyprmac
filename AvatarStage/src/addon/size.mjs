/**
 * The space of an object around its own mark: the least x, y and z, then the greatest ones, in metres. An object that is
 * mostly empty, like the picture of a person, tells its space itself.
 */
import { Box3 } from 'three'

export function sizeOf(root) {
  const { min, max } = root.userData.space ?? new Box3().setFromObject(root)
  return min.x <= max.x ? [...min.toArray(), ...max.toArray()] : undefined
}
