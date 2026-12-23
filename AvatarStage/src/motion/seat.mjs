/** Sit down on a seat that grows behind the figure, and get up again. */
import { MathUtils } from 'three'
import { scaled } from './pose.mjs'

const { degToRad, lerp, smoothstep } = MathUtils
/** The seat stands this far behind the place from which the figure hops onto it. */
export const behind = .2
const growing = .7, hopping = .5, hop = .1

/** What sitting adds to the pose: the hands rest beside the body and the tail stays above the seat. */
const sitting = {
  spine: [-3, 0, 0], armL: [-16, 7, 0, 8], armR: [-16, 7, 0, 8], handL: [-14, 8, 26, 0], handR: [-14, 8, 26, 0],
  gills: [3, .1], tail: [0, 24],
}

/** Where the seat for a figure at this place grows. */
export function seatOf({ x, z, yaw }) {
  const angle = degToRad(yaw)
  return { x: x - Math.sin(angle) * behind, z: z - Math.cos(angle) * behind, yaw }
}

/** The step of a figure at this place while it sits so far. The legs dangle with the phase. */
function on(place, sit, amount, phase = 0) {
  const seat = seatOf(place)
  return {
    x: lerp(place.x, seat.x, sit), z: lerp(place.z, seat.z, sit), yaw: place.yaw, phase, stride: 0, sit,
    seat: { ...seat, amount },
  }
}

export const sitDown = place => ({
  duration: growing + hopping,
  at: time => on(place, smoothstep(time, growing, growing + hopping), smoothstep(time, 0, growing)),
})

export const stay = (place, duration) => ({
  duration, at: time => on(place, 1, 1, 2 * Math.PI * time / 1.9),
})

/** Also from halfway up. The seat only leaves when nobody needs it any more. */
export const getUp = (place, sit = 1, amount = 1) => ({
  duration: hopping + growing,
  at: time => {
    const rest = sit * (1 - smoothstep(time, 0, hopping))
    return on(place, rest, rest ? 1 : amount * (1 - smoothstep(time, hopping, hopping + growing)))
  },
})

/** The place in front of the seat, where a figure that sits so far came from. */
export function inFront({ x, z, yaw, sit = 0 }) {
  const angle = degToRad(yaw)
  return { x: x + Math.sin(angle) * behind * sit, z: z + Math.cos(angle) * behind * sit, yaw }
}

export function seated({ sit = 0 }) {
  return { ...scaled(sitting, sit), hips: [0, hop * Math.sin(Math.PI * sit), 0] }
}
