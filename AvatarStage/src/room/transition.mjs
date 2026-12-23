/** Blend two complete room states. Neither the prior nor the requested state is changed. */
import { Color, MathUtils } from 'three'
import { maxSpots } from './spots.mjs'

const { clamp, lerp, smootherstep } = MathUtils
const from = new Color()
const to = new Color()
const tint = (a, b, t) => '#' + from.set(a).lerp(to.set(b), t).getHexString()

function mix(a, b, t) {
  const values = { ...b, color: tint(a.color, b.color, t) }
  for (const [key, value] of Object.entries(b)) {
    if (typeof value === 'number') values[key] = lerp(a[key], value, t)
  }
  return values
}

/** A new spot fades in on its own mark. If all lamps are busy, a departing one moves over. */
function blendSpots(prior, next, t) {
  const kept = new Set(next.map(spot => spot.id))
  const leaving = prior.filter(spot => !kept.has(spot.id))
  const free = maxSpots - next.length
  const reused = leaving.slice(free)
  const entering = next.map(spot => {
    const start = prior.find(({ id }) => id === spot.id) ?? reused.shift() ?? { ...spot, intensity: 0 }
    return mix(start, spot, t)
  })
  const fading = leaving.slice(0, free).map(spot => ({ ...spot, intensity: spot.intensity * (1 - t) }))
  return [...entering, ...fading]
}

export function blendRoom(prior, next, progress) {
  if (progress >= 1) return next
  const t = smootherstep(progress, 0, 1)
  return {
    ambient: lerp(prior.ambient, next.ambient, t),
    backdrop: tint(prior.backdrop, next.backdrop, t),
    spots: blendSpots(prior.spots, next.spots, t),
  }
}

/** The same values make the same text, whatever their order. */
const textOf = room => JSON.stringify(room, (_, value) =>
  value?.constructor === Object ? Object.fromEntries(Object.entries(value).sort(([a], [b]) => a < b ? -1 : 1)) : value)

/** The room at any time. Every state brings its room, but only a different one starts a new change. */
export function change(initial) {
  let from = initial, target = initial, start = 0
  const at = time => blendRoom(from, target, target.duration ? clamp((time - start) / target.duration, 0, 1) : 1)

  function set(next, time) {
    if (textOf(next) === textOf(target)) return
    from = at(time)
    target = next
    start = time
  }
  return { set, at }
}
