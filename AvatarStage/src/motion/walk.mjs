/** Turn towards the mark, walk there and turn back to the requested direction. */
import { MathUtils } from 'three'

const { clamp, lerp, smoothstep, radToDeg } = MathUtils
const speed = .78, turning = .42
export const strideLength = .6

const nearest = (from, to) => from + MathUtils.euclideanModulo(to - from + 180, 360) - 180

export function walk(from, to) {
  const dx = to.x - from.x, dz = to.z - from.z
  const distance = Math.hypot(dx, dz)
  if (distance < .01) return turnOnly(from, to)
  const heading = nearest(from.yaw, radToDeg(Math.atan2(dx, dz)))
  const final = nearest(heading, to.yaw)
  const travel = distance / speed + .3
  const duration = travel + turning

  function at(t) {
    const progress = smoothstep(clamp((t - turning * .6) / travel, 0, 1), 0, 1)
    const covered = distance * progress
    const yaw = t < duration / 2
      ? lerp(from.yaw, heading, smoothstep(t, 0, turning))
      : lerp(heading, final, smoothstep(t, duration - turning, duration))
    const moving = smoothstep(covered, 0, .12) * (1 - smoothstep(covered, distance - .12, distance))
    return { x: from.x + dx * progress, z: from.z + dz * progress, yaw,
      phase: 2 * Math.PI * covered / strideLength, stride: moving }
  }
  return { duration, at }
}

function turnOnly(from, to) {
  const final = nearest(from.yaw, to.yaw)
  const duration = Math.abs(final - from.yaw) < .5 ? 0 : .35 + Math.abs(final - from.yaw) / 260
  return {
    duration,
    at: t => {
      const progress = duration ? smoothstep(t, 0, duration) : 1
      return { x: to.x, z: to.z, yaw: lerp(from.yaw, final, progress),
        phase: 2 * Math.PI * progress, stride: .22 * Math.sin(Math.PI * progress) }
    },
  }
}

/** Arms and hips follow the steps. */
export function gait({ phase, stride }) {
  const swing = 20 * stride * Math.sin(phase)
  return {
    hips: [.012 * stride * Math.sin(phase), 0, 0],
    spine: [3 * stride, 4 * stride * Math.sin(phase), -1.5 * stride * Math.sin(phase)],
    armL: [-swing, 0, 0, 9 * stride], armR: [swing, 0, 0, 9 * stride],
    head: [-1.5 * stride, -3 * stride * Math.sin(phase), 0], tail: [15 * stride * Math.sin(phase), 6 * stride],
  }
}
