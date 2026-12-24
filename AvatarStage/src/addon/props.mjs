/** Place props and tell each one which of its functions was called last and how long ago. */
import { Group, MathUtils } from 'three'
import { beam } from './beam.mjs'
import { holder } from './holder.mjs'

const { degToRad, lerp, smoothstep } = MathUtils
const glide = .6
const channels = ['x', 'y', 'z', 'yaw', 'scale']

function prop(scene, options) {
  const group = new Group()
  scene.add(group)
  const light = beam(group, .4), place = holder({ ...options, parent: light.body, light })
  let state, from, start = 0, isLeaving = false
  const shown = time => {
    const t = smoothstep(time - start, 0, glide)
    return Object.fromEntries(channels.map(name => [name, lerp(from[name], state[name], t)]))
  }

  /** A prop that nobody has seen yet stands at its new mark at once. */
  function set(next, time) {
    if (!state || channels.some(name => next[name] !== state[name])) {
      from = state && place.item ? shown(time) : next
      start = time
    }
    state = next
    group.name = next.id
    place.set(next, time)
  }

  function draw(time) {
    const { x, y, z, yaw, scale } = shown(time)
    group.position.set(x, y, z)
    group.rotation.y = degToRad(yaw)
    group.scale.setScalar(scale)
    place.advance(time)
    place.update(place.calls(time), time)
  }
  /** The space on the stage, empty until the add-on has loaded. */
  function box() {
    group.updateMatrix()
    return place.bounds.clone().applyMatrix4(group.matrix)
  }
  /** A prop that has not loaded yet disappears at once. */
  function leave(time) {
    isLeaving = true
    if (place.item) place.leave(time)
    else place.remove()
  }

  const isGone = time => isLeaving && (!place.item || light.isOver(time))

  function remove() {
    group.removeFromParent()
    place.remove()
    light.dispose()
  }
  return { place, set, draw, box, leave, isGone, remove }
}

export function props(scene, options) {
  const shown = new Map(), leaving = new Set()
  let isDrawn = false

  function set(list, time) {
    for (const [id, item] of shown) {
      if (list.some(next => next.id === id)) continue
      item.leave(time)
      leaving.add(item)
      shown.delete(id)
    }
    for (const next of list) {
      if (!shown.has(next.id)) shown.set(next.id, prop(scene, { ...options, isDrawn }))
      shown.get(next.id).set(next, time)
    }
  }

  function draw(time) {
    isDrawn = true
    for (const item of leaving) {
      if (!item.isGone(time)) continue
      item.remove()
      leaving.delete(item)
    }
    for (const item of [...shown.values(), ...leaving]) item.draw(time)
  }

  const boxes = () => [...shown].map(([id, item]) => ({ id, box: item.box() })).filter(({ box }) => !box.isEmpty())
  const places = () => [...shown.values(), ...leaving].map(item => item.place)
  return { set, draw, boxes, places }
}
