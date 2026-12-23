/** Play the requested mark and gestures. Every value follows from the clock that is passed in. */
import { MathUtils } from 'three'
import { gestureAt } from './gestures.mjs'
import { idle } from './idle.mjs'
import { add, blend, rest } from './pose.mjs'
import { gait, walk } from './walk.mjs'

const crossfade = .22

export function performer() {
  let route = walk({ x: 0, z: 0, yaw: 0 }, { x: 0, z: 0, yaw: 0 })
  let mark, gesture, before = rest, departed = 0, started = 0

  const acting = time => gestureAt(gesture?.name, time - started) ?? rest
  const blended = time => blend(before, acting(time), MathUtils.smoothstep(time - started, 0, crossfade))

  function set(next, time) {
    const place = next.x + '/' + next.z + '/' + next.yaw
    if (place !== mark) {
      route = walk(mark === undefined ? next : route.at(time - departed), next)
      mark = place
      departed = time
    }
    if (next.gesture && next.gesture.serial !== gesture?.serial) {
      before = blended(time)
      gesture = next.gesture
      started = time
    }
  }

  function at(time) {
    const step = route.at(time - departed)
    return { pose: add(add(blended(time), idle(time)), gait(step)), step }
  }
  return { set, at }
}
