/** Hooded jacket with a coral lining. The hem hides the hips and the neckline hides the neck. */
import { CapsuleGeometry, TorusGeometry } from 'three'
import { oval, part, taper, turned } from '../shape.mjs'

const flat = .8
const profile = [[.262, .062], [.238, .092], [.205, .132], [.16, .16], [.08, .172], [-.02, .182], [-.12, .194], [-.196, .197], [-.226, .186]]

function zip(chest, material) {
  const front = y => {
    const next = profile.findIndex(([height]) => height <= y)
    const [a, r] = profile[next - 1], [b, s] = profile[next]
    return flat * (r + (s - r) * (a - y) / (a - b))
  }
  const path = [.2, .15, .08, 0, -.08, -.16, -.212].map(y => [0, y, front(y) + .001])
  part(chest, 'Placket', taper(path, () => .0082), material.lining)
  part(chest, 'Zip', taper(path.map(([x, y, z]) => [x, y, z + .0055]), () => .0042), material.metal)
  oval(chest, 'Zip pull', material.metal, [0, .168, front(.168) + .012], [.0062, .015, .0045], 16)
}

function hood(chest, material) {
  const collar = part(chest, 'Hood', new TorusGeometry(.107, .042, 20, 56).rotateX(Math.PI / 2), material.jacket, [0, .226, -.012])
  collar.scale.set(1.06, .92, .98)
  collar.rotation.x = .2
  const inner = part(chest, 'Hood lining', new TorusGeometry(.084, .031, 16, 56).rotateX(Math.PI / 2), material.lining, [0, .243, -.008])
  inner.rotation.x = .2
  oval(chest, 'Hood back', material.jacket, [0, .176, -.118], [.142, .088, .066])
  for (const side of [-1, 1]) {
    const cord = [[side * .046, .196, .118], [side * .051, .15, .135], [side * .047, .095, .142]]
    part(chest, 'Cord', taper(cord, () => .0052), material.lining)
    part(chest, 'Cord end', new CapsuleGeometry(.0072, .014, 6, 12), material.metal, cord.at(-1))
  }
}

export function torso(chest, material) {
  part(chest, 'Jacket', turned(profile, flat), material.jacket)
  const hem = part(chest, 'Hem', new TorusGeometry(.183, .0165, 14, 64).rotateX(Math.PI / 2), material.lining, [0, -.222, 0])
  hem.scale.z = flat
  zip(chest, material)
  hood(chest, material)
  for (const side of [-1, 1]) {
    const pocket = [[side * .062, -.075, .1455], [side * .1, -.125, .1315], [side * .121, -.165, .1225]]
    part(chest, 'Pocket', taper(pocket, () => .006), material.lining)
  }
}
