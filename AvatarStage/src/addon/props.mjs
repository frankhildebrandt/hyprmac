/** Place props and tell each one which of its functions was called last and how long ago. */
import { Group, MathUtils } from 'three'
import { holder } from './holder.mjs'

const { degToRad, lerp, smoothstep } = MathUtils
const glide = .6
const channels = ['x', 'y', 'z', 'yaw', 'scale']

/** Remember when a call arrived. Calls from before the first sight count as finished. */
function clock() {
  const serials = {}, starts = {}
  function set(calls, time) {
    for (const [name, { serial }] of Object.entries(calls)) {
      if (serial === serials[name]) continue
      starts[name] = name in serials ? time : -Infinity
      serials[name] = serial
    }
  }
  const at = (calls, time) => Object.fromEntries(Object.entries(calls).map(
    ([name, { values, previous }]) => [name, { values, previous, since: time - starts[name] }]))
  return { set, at }
}

function prop(scene, options) {
  const group = new Group()
  scene.add(group)
  const place = holder({ ...options, parent: group })
  const calls = clock()
  let state, from, start = 0
  const shown = time => {
    const t = smoothstep(time - start, 0, glide)
    return Object.fromEntries(channels.map(name => [name, lerp(from[name], state[name], t)]))
  }

  function set(next, time) {
    if (!state || channels.some(name => next[name] !== state[name])) {
      from = state ? shown(time) : { ...next, scale: 0 }
      start = time
    }
    state = next
    group.name = next.id
    calls.set(next.calls, time)
    place.use(next.source)
  }

  function draw(time) {
    const { x, y, z, yaw, scale } = shown(time)
    group.position.set(x, y, z)
    group.rotation.y = degToRad(yaw)
    group.scale.setScalar(scale)
    place.update(calls.at(state.calls, time), time)
  }
  /** The space on the stage, empty until the add-on has loaded. */
  function box() {
    group.updateMatrix()
    return place.bounds.clone().applyMatrix4(group.matrix)
  }
  return { set, draw, box, remove: () => group.removeFromParent() }
}

export function props(scene, options) {
  const shown = new Map()

  function set(list, time) {
    for (const [id, item] of shown) {
      if (list.some(next => next.id === id)) continue
      item.remove()
      shown.delete(id)
    }
    for (const next of list) {
      if (!shown.has(next.id)) shown.set(next.id, prop(scene, options))
      shown.get(next.id).set(next, time)
    }
  }

  function draw(time) {
    for (const item of shown.values()) item.draw(time)
  }

  const boxes = () => [...shown].map(([id, item]) => ({ id, box: item.box() })).filter(({ box }) => !box.isEmpty())
  return { set, draw, boxes }
}
