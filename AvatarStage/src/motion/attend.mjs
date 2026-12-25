/**
 * Turn a pose towards a goal. It only changes pose channels, so every figure can point. The
 * proportions are those of a figure of the usual height and scale with others.
 */
import { Euler, MathUtils, Quaternion, Vector3 } from 'three'
import { usualHeight } from '../camera.mjs'

const { clamp, degToRad, lerp, radToDeg } = MathUtils
const waist = new Vector3(0, .418, 0), shoulder = new Vector3(.149, .386, 0), eyes = 1.1
const pointingHand = [9, 7, 0, 34]

const mix = (a, b, t) => a.map((value, i) => lerp(value, b[i], t))
const plus = (a, b) => a.map((value, i) => value + b[i])

/** The straight arm whose direction comes closest without swinging far across the body. */
function reach({ x, y, z }, side) {
  const forward = clamp(Math.atan(-z * y / (y * y + .1)), -.6, .9)
  const outward = Math.atan2(side * x, -y * Math.cos(forward) + z * Math.sin(forward))
  return [radToDeg(forward), clamp(radToDeg(outward), 15, 145), 0, 4]
}

/** What the figure attends to. While it points at the display, no notice makes it look away. */
export const aimOf = (display, notice) => display?.strength ? display : notice ?? display

/**
 * A gesture belongs to the audience, so arm and eyes return to it. A step only needs the arms. While the figure mirrors
 * a person, that person decides where it looks.
 */
export const yielding = (aim, busy, stride, mirroring = 0) =>
  ({ ...aim, strength: aim.strength * (1 - busy) * (1 - stride), look: aim.look * (1 - .8 * busy) * (1 - mirroring) })

export function attend(pose, aim, height) {
  if (!aim || !aim.look && !aim.strength) return pose
  const goal = aim.goal.clone().multiplyScalar(usualHeight / height)
  const bearing = clamp(radToDeg(Math.atan2(goal.x, goal.z)), -78, 78)
  const elevation = radToDeg(Math.atan2(goal.y - eyes, Math.hypot(goal.x, goal.z)))
  const turn = .3 * bearing * Math.max(aim.look, .8 * aim.strength)
  const spine = plus(pose.spine, [0, turn, 0])
  const head = plus(pose.head, [-.8 * clamp(elevation, -28, 40) * aim.look, (bearing - turn) * aim.look, 0])
  if (!aim.strength) return { ...pose, spine, head }

  const side = aim.above ? aim.sign : Math.sign(goal.x) || aim.sign
  const [arm, hand] = side > 0 ? ['armL', 'handL'] : ['armR', 'handR']
  const chest = new Quaternion().setFromEuler(new Euler(...spine.map(degToRad)))
  const way = goal.sub(waist).applyQuaternion(chest.invert()).sub(shoulder.clone().setX(side * shoulder.x))
  return {
    ...pose, spine, head, [arm]: mix(pose[arm], reach(way, side), aim.strength),
    [hand]: mix(pose[hand], pointingHand, aim.strength),
  }
}
