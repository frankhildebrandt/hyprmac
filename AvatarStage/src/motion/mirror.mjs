/**
 * The figure does what a person in front of the camera does, like their picture in a mirror. The movements arrive one by
 * one, so nothing is known in advance. BetterCam sends angles in degrees away from the usual posture of the person: yaw
 * towards their left, pitch downwards and roll towards their right shoulder. closed and smile go from 0 to 1.
 */
import { MathUtils } from 'three'

const { clamp, lerp, smoothstep } = MathUtils
/** From one movement to the next, so that a slow camera does not show. */
const gliding = .04
/** The figure joins in, waits for a face that is hidden for a moment, and then goes back to its own life. */
const joining = .4, pausing = .7, resting = .8
/** Further than this the head would come through the shoulders. */
const farthest = { yaw: 60, pitch: 32, roll: 32 }
/** The spine takes this part of a movement. */
const bent = .22
const still = { yaw: 0, pitch: 0, roll: 0, closed: 0, smile: 0 }

const mix = (a, b, t) => Object.fromEntries(Object.keys(still).map(name => [name, lerp(a[name], b[name], t)]))

function limited(movement) {
  const angles = Object.entries(farthest).map(([name, most]) => [name, clamp(movement[name], -most, most)])
  return { ...movement, ...Object.fromEntries(angles) }
}

export function mirror() {
  let from = still, to = still, changed = 0, resumed = 0, before = 0, last = -Infinity

  const movementAt = time => mix(from, to, clamp((time - changed) / gliding, 0, 1))
  const strengthAt = time =>
    lerp(before, 1, smoothstep(time, resumed, resumed + joining)) * (1 - smoothstep(time - last, pausing, pausing + resting))

  /** What the person does from now on. */
  function follow(movement, time) {
    if (time - last > pausing) [before, resumed] = [strengthAt(time), time]
    from = movementAt(time)
    to = limited(movement)
    changed = last = time
  }

  /** Nothing as long as nobody is there. */
  function at(time) {
    const strength = strengthAt(time)
    return strength > 0 ? { strength, ...movementAt(time) } : undefined
  }
  return { follow, at }
}

/** The person takes over head and face. Arms, mouth shapes and the way to a mark stay with the figure. */
export function mirrored(pose, seen) {
  if (!seen) return pose
  const { strength, yaw, pitch, roll, closed, smile } = seen
  const turned = [pitch, -yaw, -roll], part = share => turned.map(angle => share * angle)
  const towards = (values, goal) => values.map((value, i) => lerp(value, goal[i], strength))
  const [open, width, curve] = pose.mouth, [lids, tilt] = pose.lids
  return {
    ...pose,
    head: towards(pose.head, part(1 - bent)),
    spine: towards(pose.spine, part(bent)),
    lids: [lerp(lids, lerp(.06 + .1 * smile, 1, closed), strength), lerp(tilt, 6 * smile, strength)],
    mouth: [open + .14 * smile * strength, width + .06 * smile * strength, lerp(curve, lerp(.25, 1, smile), strength)],
    gills: [pose.gills[0] + 9 * smile * strength, pose.gills[1] + .5 * smile * strength],
  }
}
