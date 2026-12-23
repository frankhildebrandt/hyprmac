/** Notices float in front of everything and keep their size, whatever the camera shows. */
import { Group, MathUtils, Mesh, MeshBasicMaterial, PlaneGeometry, Vector3 } from 'three'
import { follow } from '../follow.mjs'
import { feeling } from '../motion/feeling.mjs'
import { board } from './board.mjs'
import { height, plate, width } from './plate.mjs'
import { colours } from './sign.mjs'

const { degToRad, lerp, smoothstep } = MathUtils
const distance = 1, ratio = width / height
/** The first row starts here, further ones follow in this rhythm. Shares of the window and of a notice. */
const edge = .02, rhythm = .88
const rippling = 3
/** The largest share of the height that the picture keeps free. */
const most = .56

/** The width of a notice as a share of the height of the window. */
const widthAt = aspect => Math.min(.66, aspect * (aspect < 1 ? .84 : .47))

export function notices(scene, createPlate = plate) {
  const group = new Group(), shown = board(), plates = new Map()
  group.name = 'Notices'
  scene.add(group)
  let attention, side = follow(1, .8)
  const crowd = follow(0, .9), rows = follow(0, .9), stack = follow(0, .9), spread = follow(0, .9)

  function create(id) {
    const face = createPlate()
    const mesh = new Mesh(new PlaneGeometry(ratio, 1), new MeshBasicMaterial({
      map: face.texture, transparent: true, depthTest: false, depthWrite: false, toneMapped: false, fog: false,
    }))
    mesh.renderOrder = 10
    group.add(mesh)
    plates.set(id, { face, mesh })
  }

  function remove(id) {
    const { face, mesh } = plates.get(id)
    mesh.removeFromParent()
    mesh.geometry.dispose()
    mesh.material.dispose()
    face.dispose()
    plates.delete(id)
  }

  /**
   * Units are shares of the height of the window. Spread out, the third and the fourth notice stand on
   * the other side, so that nothing hangs down in front of the display.
   */
  function place(mesh, { presence, row: order }, aspect, own, spread) {
    const isNarrow = aspect < 1, over = isNarrow ? 0 : spread * smoothstep(order, 1, 2)
    const sign = lerp(own, -own, over), row = order - 2 * over
    const wide = widthAt(aspect), high = wide / ratio
    const away = 1 - presence
    const x = isNarrow ? 0 : sign * (aspect / 2 - wide / 2 - .022 + away * .22)
    mesh.position.set(x, .5 - high / 2 - edge - row * high * rhythm + (isNarrow ? away * .12 : 0), -away * .3)
    mesh.rotation.set(isNarrow ? degToRad(70) * away : 0, isNarrow ? 0 : sign * degToRad(lerp(3, 82, away)), 0)
    mesh.scale.setScalar(high)
    mesh.material.opacity = smoothstep(presence, 0, .55) * lerp(.35, 1, isNarrow ? 1 : Math.abs(sign))
  }

  const latest = visible => visible.reduce((a, b) => a && a.call < b.call ? a : b, undefined)

  /** A coloured wave through the grid that starts at the notices. Trouble is brighter. */
  function ripple(time) {
    const calling = latest(shown.at(time))
    if (!calling || calling.call > rippling) return undefined
    const { kind } = calling.notice
    return { age: calling.call, colour: colours[kind], side: side.at(time), strength: ['warning', 'error'].includes(kind) ? 1.4 : .9 }
  }

  /** The answer of the figure's face to the newest notice. */
  function answer(time) {
    const calling = latest(shown.at(time))
    return calling && feeling(calling.notice.kind, calling.call)
  }

  /** The figure looks at the newest notice, from its own side of the picture. */
  function glance(visible, camera) {
    const newest = latest(visible)
    if (!newest) return undefined
    const look = smoothstep(newest.call, .15, .6) * (1 - smoothstep(newest.call, 1.5, 2.3)) * newest.presence
    if (!look) return undefined
    const goal = plates.get(newest.id).mesh.getWorldPosition(new Vector3())
    goal.sub(camera.position).multiplyScalar(camera.position.length() * .6).add(camera.position)
    return { goal, look, strength: 0, sign: 1, above: false }
  }

  function set(list, time) {
    shown.set(list, time)
    crowd.go(Math.min(1, list.length), time)
    rows.go(Math.min(2, list.length), time)
    stack.go(list.length, time)
  }

  /**
   * What the picture should keep free: at the side, from 0 to 2 and positive on the right, or above, as a
   * share of the height. In a narrow window all notices stand in one column. They never take much more than half of it.
   */
  function covered(time, aspect) {
    const wide = widthAt(aspect), high = wide / ratio, visible = (aspect < 1 ? stack : rows).at(time)
    return {
      side: side.at(time) * crowd.at(time) * 2 * (wide + .03) / aspect,
      top: Math.min(most, visible * high * rhythm + crowd.at(time) * (edge + high * (1 - rhythm))),
    }
  }

  /** Notices take the side that the display leaves free, the first one at once. They spread out above a group. */
  function draw(time, camera, free, isGroup = false) {
    const visible = shown.at(time)
    if (!plates.size) side = follow(free === 'left' ? -1 : 1, .8)
    side.go(free === 'left' ? -1 : 1, time)
    spread.go(isGroup ? 1 : 0, time)
    for (const id of plates.keys()) if (!visible.some(item => item.id === id)) remove(id)
    group.position.copy(camera.position)
    group.quaternion.copy(camera.quaternion)
    group.scale.setScalar(2 * distance * Math.tan(degToRad(camera.fov / 2)))
    group.translateZ(-distance)
    for (const item of visible) {
      if (!plates.has(item.id)) create(item.id)
      const { face, mesh } = plates.get(item.id)
      face.draw(item)
      place(mesh, item, camera.aspect, side.at(time), spread.at(time))
    }
    group.updateMatrixWorld(true)
    attention = glance(visible, camera)
  }
  return { set, draw, covered, ripple, feeling: answer, get attention() { return attention } }
}
