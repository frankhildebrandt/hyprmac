/** Ways across the stage that do not lead through a prop. */

/** Half the width of a walking figure with some air. */
const clearance = .38, stride = .05

const isInside = ({ min, max }, x, z) =>
  x > min.x - clearance && x < max.x + clearance && z > min.z - clearance && z < max.z + clearance

export function isClear(from, to, boxes) {
  const dx = to.x - from.x, dz = to.z - from.z, count = Math.ceil(Math.hypot(dx, dz) / stride) || 1
  return Array.from({ length: count + 1 }, (_, i) => i / count)
    .every(t => !boxes.some(box => isInside(box, from.x + dx * t, from.z + dz * t)))
}
