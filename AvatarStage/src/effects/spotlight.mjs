/** The house lights go down, two beams search the stage and meet on the figure. */
import { MathUtils } from 'three'

const { lerp, smootherstep } = MathUtils
/** How long the search takes, until the light has returned. */
export const searching = 6.4
const found = 3.1
const colors = ['#9fe2ff', '#ffe0b0']

/** Both beams swing in opposite curves that end on the figure. */
function beam(side, age, dark, { mark, height }) {
  const search = 1 - smootherstep(age, .9, found)
  const swing = age * 1.9 + (side > 0 ? 0 : 1.2)
  return {
    id: side > 0 ? 'follow-right' : 'follow-left', color: colors[side > 0 ? 1 : 0],
    x: mark.x + side * 3.2, y: 4.6, z: mark.z + 2.4,
    targetX: mark.x + search * side * 2.3 * Math.cos(swing), targetZ: mark.z + search * (.5 * Math.sin(swing * 1.4) - .4),
    targetY: lerp(height * .55, 0, search), angle: lerp(20, 15, search), intensity: dark * lerp(1.25, 1.5, search),
    beam: dark * lerp(1.1, 2.6, search),
  }
}

/** The room grows darker for the time of an effect. */
export function dusk(room, age, duration, level) {
  const light = lerp(1, level, smootherstep(age, 0, .8) * (1 - smootherstep(age, duration - 1.2, duration)))
  return { ...room, ambient: room.ambient * light, spots: room.spots.map(spot => ({ ...spot, intensity: spot.intensity * light })) }
}

/** The room at an age of the effect. It never needs more than the three lamps of the stage. */
export function spotlight(room, age, subject) {
  const dark = smootherstep(age, 0, .9) * (1 - smootherstep(age, searching - 1.5, searching))
  if (dark === 0) return room
  const [key] = room.spots
  return {
    ...room, ambient: room.ambient * lerp(1, .16, dark),
    spots: [
      ...key ? [{ ...key, intensity: key.intensity * lerp(1, .12, dark) }] : [],
      ...[-1, 1].map(side => beam(side, age, dark, subject)),
    ],
  }
}
