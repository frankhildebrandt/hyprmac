/** Play the requested mark and gestures. A gesture from before the first state is over. Every value follows from the clock that is passed in. */
import { MathUtils } from 'three'
import { cues } from './cue.mjs'
import { effort, gestureAt } from './gestures.mjs'
import { idle } from './idle.mjs'
import { add, blend, rest } from './pose.mjs'
import { gait, walk } from './walk.mjs'

const crossfade = .22

export function performer() {
  const isNew = cues()
  let route = walk({ x: 0, z: 0, yaw: 0 }, { x: 0, z: 0, yaw: 0 })
  let mark, gesture, before = rest, departed = 0, started = 0

  const acting = time => gestureAt(gesture?.name, time - started) ?? rest
  const blended = time => blend(before, acting(time), MathUtils.smoothstep(time - started, 0, crossfade))

  function set(next, time) {
    const first = mark === undefined
    const place = next.x + '/' + next.z + '/' + next.yaw
    if (place !== mark) {
      route = walk(first ? next : route.at(time - departed), next)
      mark = place
      departed = time
    }
    if (isNew(next.gesture)) {
      before = blended(time)
      gesture = next.gesture
      started = time
    }
  }

  function at(time) {
    const step = route.at(time - departed)
    return { pose: add(add(blended(time), idle(time)), gait(step)), step, busy: effort(gesture?.name, time - started) }
  }
  return { set, at }
}
