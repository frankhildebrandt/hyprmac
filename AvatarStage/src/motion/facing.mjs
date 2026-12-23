/** Turn the whole figure to what it presents. Its face stays with the audience unless it looks there. */
import { MathUtils } from 'three'
import { add } from './pose.mjs'

const { clamp, lerp, radToDeg } = MathUtils
/** The share of the way to the display that the body turns at most, and the furthest direction. */
const most = .5, furthest = 110
/** Two short steps carry the body around. */
const stepping = .24

/**
 * The step with the direction of the body. The goal is seen from the mark of the figure before it turns.
 * A walk keeps its own direction, and a gesture belongs to the audience.
 */
export function facing(aim, step, busy) {
  if (!aim) return step
  const bearing = clamp(radToDeg(Math.atan2(aim.goal.x, aim.goal.z)), -furthest, furthest)
  const turn = most * bearing * aim.facing * (1 - step.stride) * (1 - .5 * busy)
  const stride = stepping * aim.turning * Math.min(1, Math.abs(bearing) / 45)
  const legs = stride > step.stride ? { stride, phase: 2 * Math.PI * aim.turned } : {}
  return { ...step, ...legs, yaw: step.yaw + turn }
}

/** Neck and waist take the turn of the body back as far as the figure does not look at its goal. */
export function towardsAudience(pose, turn, look) {
  const back = -turn * (1 - look)
  return add(pose, { spine: [0, lerp(0, back, .2), 0], head: [0, lerp(0, back, .8), 0] })
}
