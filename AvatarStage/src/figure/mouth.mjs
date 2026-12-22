/** A drawn mouth that follows the curved face. Open, width and smile cover the speech shapes. */
import { Color, Float32BufferAttribute, MathUtils } from 'three'
import { grid, part } from '../shape.mjs'
import { front } from './head.mjs'

const columns = 40, rows = 10
const half = .104, center = -.062
const dark = new Color('#4a1526'), tongue = new Color('#f0776c')

/** Upper and lower lip height at s from -1 to 1. A closed mouth keeps a thin visible line. */
function lips(s, open, smile) {
  const bow = 1 - s * s
  const upper = center + .034 * smile * s * s + .006 * open * bow
  return [upper + .0026, upper - .0026 * Math.sqrt(bow + .15) - .092 * open * bow ** .62]
}

export function mouth(skull, material) {
  const opening = part(skull, 'Mouth', grid(columns, rows, () => [0, 0, 0]), material.mouth)
  opening.geometry.setAttribute('color', new Float32BufferAttribute((columns + 1) * (rows + 1) * 3, 3))
  opening.castShadow = false
  opening.frustumCulled = false
  const { position, color } = opening.geometry.attributes
  const tone = new Color()

  return ([open, width, smile]) => {
    for (let j = 0, index = 0; j <= rows; j++) {
      for (let i = 0; i <= columns; i++, index++) {
        const s = 2 * i / columns - 1, v = j / rows
        const [upper, lower] = lips(s, Math.max(0, open), smile)
        const x = s * half * width, y = MathUtils.lerp(upper, lower, v)
        position.setXYZ(index, x, y, front(x, y) + .0016)
        const depth = MathUtils.smoothstep(v - .32 * s * s, .5, .72) * MathUtils.smoothstep(open, .06, .3)
        tone.copy(dark).lerp(tongue, depth)
        color.setXYZ(index, tone.r, tone.g, tone.b)
      }
    }
    position.needsUpdate = color.needsUpdate = true
    opening.geometry.computeVertexNormals()
  }
}
