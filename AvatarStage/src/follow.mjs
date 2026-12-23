import { MathUtils } from 'three'

const { lerp, smootherstep } = MathUtils

/** A value on its way to a goal. A new goal starts from the visible value. */
export function follow(value, seconds) {
  let from = value, to = value, start = 0, duration = seconds
  const at = time => lerp(from, to, smootherstep(time - start, 0, duration))
  function go(goal, time, within = seconds) {
    if (goal === to) return
    from = at(time)
    to = goal
    start = time
    duration = within
  }
  return { at, go }
}
