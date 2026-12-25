/** A projector in the floor. The open points float one below the other in its column of light. */
import { column } from './column.mjs'
import { label } from './label.mjs'
import { changes, limit } from './points.mjs'
import { sparks } from './sparks.mjs'

const pitch = .28, middle = 1.04, foot = .06, radius = .58, calm = .32

/** Seconds after a call. The others wait until a decided point has dissolved. */
const green = 1.2, dissolved = 2.1, faded = .5, glide = .6

export default function openPoints({ THREE, shape }) {
  const { lerp, smoothstep } = THREE.MathUtils
  const root = new THREE.Group()
  const metal = new THREE.MeshStandardMaterial({ color: '#16293a', roughness: .35, metalness: .6 })
  const lamp = new THREE.MeshBasicMaterial({ color: '#8cecff', toneMapped: false })
  shape.part(root, 'Projector', new THREE.CylinderGeometry(.5, .54, .045, 64), metal, [0, .0225, 0])
  for (const [size, thickness] of [[.45, .012], [.24, .006], [.09, .009]]) {
    shape.part(root, 'Ring', new THREE.TorusGeometry(size, thickness, 12, 96).rotateX(Math.PI / 2), lamp, [0, .047, 0])
  }
  const light = column(THREE, radius)
  light.mesh.position.y = foot
  root.add(light.mesh)

  // A call can replace all points at once. The camera measures the lines before the first one is visible.
  const slots = Array.from({ length: 2 * limit }, (_, i) => {
    const slot = { ...label(THREE), dust: sparks(THREE, i) }
    slot.mesh.position.y = heightOf(i % limit - (limit - 1) / 2)
    slot.mesh.visible = false
    slot.mesh.add(slot.dust.points)
    root.add(slot.mesh)
    return slot
  })
  light.draw(reach(limit), 1, 0)

  function heightOf(place) { return middle - place * pitch }

  /** The column ends above the first line and stays low while nothing is open. */
  function reach(count) { return count ? heightOf(-(count - 1) / 2) + .3 - foot : calm }

  /** How visible a line is and how far it has risen. */
  function fade({ from, to, isDecided }, since, start) {
    if (to === undefined) {
      const gone = isDecided ? smoothstep(since, green, dissolved) : smoothstep(since, 0, faded)
      return { opacity: 1 - gone, rise: isDecided ? .09 * gone : 0 }
    }
    if (from !== undefined) return { opacity: 1, rise: 0 }
    const come = smoothstep(since, start + .3, start + .8)
    return { opacity: come, rise: .12 * (come - 1) }
  }

  function line({ mesh, write, dust }, row, since, start) {
    const { opacity, rise } = row ? fade(row, since, start) : { opacity: 0 }
    mesh.visible = opacity > 0
    if (!mesh.visible) return
    const { from = row.to, to = from } = row
    write(row)
    mesh.material.opacity = opacity
    mesh.position.y = rise + lerp(heightOf(from), heightOf(to), smoothstep(since, start, start + glide))
    dust.draw(row.isDecided ? since - green : -1)
  }

  let written, change
  function update({ show: { values, previous, since } }, time) {
    const both = JSON.stringify([previous.entries, values.entries])
    if (written !== both) change = changes(previous.entries, values.entries)
    written = both
    const { rows, before, after } = change
    const leaving = rows.filter(({ to }) => to === undefined)
    const start = leaving.some(({ isDecided }) => isDecided) ? dissolved - .2 : leaving.length ? faded : 0
    slots.forEach((slot, i) => line(slot, rows[i], since, start))
    const height = lerp(reach(before), reach(after), smoothstep(since, start, start + glide))
    light.draw(height, .92 + .08 * Math.sin(1.3 * time), time)
  }
  return { root, update }
}
