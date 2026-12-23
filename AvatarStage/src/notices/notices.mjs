/** Notices float in front of everything and keep their size, whatever the camera shows. */
import { Group, MathUtils, Mesh, MeshBasicMaterial, PlaneGeometry, Vector3 } from 'three'
import { follow } from '../follow.mjs'
import { board } from './board.mjs'
import { height, plate, width } from './plate.mjs'

const { degToRad, lerp, smoothstep } = MathUtils
const distance = 1, ratio = width / height

export function notices(scene, createPlate = plate) {
  const group = new Group(), shown = board(), plates = new Map()
  group.name = 'Notices'
  scene.add(group)
  let attention, side = follow(1, .8)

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

  /** Units are shares of the height of the window. */
  function place(mesh, { presence, row }, aspect, sign) {
    const isNarrow = aspect < 1
    const wide = Math.min(.66, aspect * (isNarrow ? .84 : .5)), high = wide / ratio
    const away = 1 - presence
    const x = isNarrow ? 0 : sign * (aspect / 2 - wide / 2 - .022 + away * .22)
    mesh.position.set(x, .5 - high / 2 - .02 - row * high * .84 + (isNarrow ? away * .12 : 0), -away * .3)
    mesh.rotation.set(isNarrow ? degToRad(70) * away : 0, isNarrow ? 0 : sign * degToRad(lerp(3, 82, away)), 0)
    mesh.scale.setScalar(high)
    mesh.material.opacity = smoothstep(presence, 0, .55) * lerp(.35, 1, isNarrow ? 1 : Math.abs(sign))
  }

  /** The figure looks at the newest notice, from its own side of the picture. */
  function glance(visible, camera) {
    const newest = visible.reduce((a, b) => a && a.age <= b.age ? a : b, undefined)
    if (!newest) return undefined
    const look = smoothstep(newest.age, .15, .6) * (1 - smoothstep(newest.age, 1.5, 2.3)) * newest.presence
    if (!look) return undefined
    const goal = plates.get(newest.id).mesh.getWorldPosition(new Vector3())
    goal.sub(camera.position).multiplyScalar(camera.position.length() * .6).add(camera.position)
    return { goal, look, strength: 0, sign: 1, above: false }
  }

  /** Notices take the side that the display leaves free, the first one at once. */
  function draw(time, camera, free) {
    const visible = shown.at(time)
    if (!plates.size) side = follow(free === 'left' ? -1 : 1, .8)
    side.go(free === 'left' ? -1 : 1, time)
    for (const id of plates.keys()) if (!visible.some(item => item.id === id)) remove(id)
    group.position.copy(camera.position)
    group.quaternion.copy(camera.quaternion)
    group.scale.setScalar(2 * distance * Math.tan(degToRad(camera.fov / 2)))
    group.translateZ(-distance)
    for (const item of visible) {
      if (!plates.has(item.id)) create(item.id)
      const { face, mesh } = plates.get(item.id)
      face.draw(item.notice, item.age, item.progress)
      place(mesh, item, camera.aspect, side.at(time))
    }
    group.updateMatrixWorld(true)
    attention = glance(visible, camera)
  }
  return { set: shown.set, draw, get attention() { return attention } }
}
