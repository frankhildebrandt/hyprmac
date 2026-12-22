/** The broad head is one closed surface. Every facial part is placed on it with front(x, y). */
import { Color, MathUtils } from 'three'
import { grid, oval, part, shade, weld } from '../shape.mjs'
import { colors } from './palette.mjs'

const { smoothstep } = MathUtils
const height = .212, depth = .215, round = 2.35
const lift = .235

/** Cheeks are wider than the crown and the snout reaches forward below the eyes. */
const width = y => .292 - .055 * smoothstep(y, -.02, height) - .03 * smoothstep(-y, .07, height)
const reach = y => depth + .035 * Math.exp(-(((y + .045) / .085) ** 2))
const bend = (value, power) => Math.sign(value) * Math.abs(value) ** power

export function front(x, y) {
  const inside = 1 - Math.abs(x / width(y)) ** round - Math.abs(y / height) ** round
  return reach(y) * Math.max(0, inside) ** (1 / round)
}

function surface(u, v) {
  const around = 2 * Math.PI * u, down = Math.PI * v
  const y = height * bend(Math.cos(down), 2 / round)
  const ring = Math.sin(down) ** (2 / round)
  const z = Math.cos(around)
  return [width(y) * ring * bend(Math.sin(around), 2 / round), y,
    (z > 0 ? reach(y) : depth * .94) * ring * bend(z, 2 / round)]
}

const [skin, pale, blush] = [colors.skin, colors.pale, colors.blush].map(c => new Color(c))

function complexion({ x, y, z }, tone) {
  tone.copy(skin).lerp(pale, smoothstep(z, -.02, .16) * smoothstep(-y, -.035, .085))
  const cheek = Math.hypot(Math.abs(x) - .2, (y + .052) * 1.25)
  if (z > 0) tone.lerp(blush, .72 * (1 - smoothstep(cheek, .008, .062)))
}

const freckles = [[-.05, .165], [.012, .186], [.066, .158], [-.115, .14], [.128, .148], [.002, .142], [-.171, .108], [.182, .1]]

export function head(parent, material) {
  const columns = 96
  const shape = shade(weld(grid(columns, 72, surface), columns), complexion)
  const skull = part(parent, 'Skull', shape, material.face, [0, lift, 0])
  for (const [i, [x, y]] of freckles.entries()) {
    const size = .0075 + .0035 * (i % 3)
    const spot = oval(skull, 'Freckle', material.mark, [x, y, front(x, y) - .001], [size, size * .8, .003], 16)
    spot.rotation.set(-1.15 * y / height, 1.1 * x / width(y), 0)
  }
  for (const side of [-1, 1]) {
    oval(skull, 'Nostril', material.lip, [side * .021, .002, front(.021, .002) - .001], [.0052, .0038, .003], 12)
  }
  return skull
}
