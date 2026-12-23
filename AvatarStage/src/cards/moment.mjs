/**
 * Everything that moves on a card, as shares of 1 at any time. Entries are list items or values of a
 * chart. New values continue from the visible ones, so live data glides instead of starting over.
 */
import { MathUtils } from 'three'
import { extremes } from './number.mjs'

const { lerp, smootherstep, smoothstep } = MathUtils
/** The glass opens first, then the content follows. */
const opening = .45, stagger = .11, slowest = 1.6, counting = 1.2, latest = 8
const dimmed = .5
/** So many changes in a row are remembered while they are still on their way. */
const longest = 6

/** WebKit paints a gradient white if it is almost transparent. The first moment of an entrance is therefore still empty. */
const visible = share => share < .001 ? 0 : share

/** On the way to nothing or away from it, a scale keeps its other value. */
export const held = (from, to, share) => lerp(from || to, to || from || 0, share)

export function moment() {
  let values = [], count = 0, focus = 0, arrivals = [], changed = 0, born, last = 0
  let caption, renewed
  let before = { values: [], range: extremes([]), chosen: [] }
  /** The last changes, the newest first. */
  let changes = []

  /** The time between two entries. Many of them hurry, so that the last one does not come too late. */
  const rhythm = many => Math.min(stagger, slowest / Math.max(1, many))

  const settledAt = (since, i) => smootherstep(since - Math.min(i, latest) * .06, 0, counting), settling = (time, i) => settledAt(time - changed, i)
  const valueAt = (time, i) => lerp(before.values[i] ?? 0, values[i] ?? 0, settling(time, i))
  /** What follows from all values moves from its visible state to the next one. Every change starts at the state of the one before, which counts until the last value has settled. */
  const glideAt = (time, measure, i, mix, k = 0) => {
    const { values: list, start } = changes[k], isMoving = changes[k + 1] && settledAt(time - start, latest) < 1
    return mix(isMoving ? glideAt(start, measure, i, mix, k + 1) : undefined, measure(list), isMoving ? settledAt(time - start, i) : 1)
  }
  const arrivalAt = (time, { start, from, to }) => visible(lerp(from, to, smootherstep(time - start, 0, .7)))
  /** Each end of the scale moves together with the value that defines it. No visible value lies outside. */
  const rangeAt = time => {
    const { low, high, below } = extremes(values), shown = extremes(values.map((_, i) => valueAt(time, i))), at = edge => settling(time, Math.max(0, values.indexOf(edge)))
    return {
      low: Math.min(shown.low, lerp(before.range.low, low, at(low))),
      high: Math.max(shown.high, lerp(before.range.high, high, at(high))),
      below: lerp(before.range.below, below, settling(time, 0)),
    }
  }
  const chosenAt = (time, i) => lerp(before.chosen[i] ?? 0, Number(focus === i + 1), smoothstep(time - changed, 0, .45))
  /** As much as one entry is chosen, the others step back. */
  function lightAt(time, i) {
    let others = 0
    for (let k = 0; k < count; k++) if (k !== i) others += chosenAt(time, k)
    return 1 - (1 - dimmed) * Math.min(1, others)
  }

  /** Entries that are already visible stay, further ones follow one after the other. */
  function reveal(shown, time) {
    const next = Array.from({ length: count }, (_, i) => arrivals[i] ?? { start: 0, from: 0, to: 0 })
    const step = rhythm(next.filter((entry, i) => i < shown && !entry.to).length)
    let order = 0
    arrivals = next.map((entry, i) => {
      const to = i < shown ? 1 : 0
      if (to === entry.to) return entry
      return { from: arrivalAt(time, entry), to, start: time + (to ? order++ * step : 0) }
    })
  }

  function set(next, time) {
    const isFirst = born === undefined, start = isFirst ? time + opening : time
    if (isFirst) born = start
    else if (next.caption !== caption) renewed = time
    caption = next.caption
    const wanted = next.values ?? []
    before = {
      values: isFirst ? next.origins ?? [] : values.map((_, i) => valueAt(time, i)), range: isFirst ? extremes(wanted) : rangeAt(time),
      chosen: Array.from({ length: count }, (_, i) => chosenAt(time, i)),
    }
    values = wanted
    count = next.count
    focus = next.focus ?? 0
    changed = start
    changes = [{ values, start }, ...changes].slice(0, longest)
    reveal(next.shown ?? count, start)
    last = start + 2 + count * rhythm(count)
  }

  const enterAt = (time, order) => visible(smootherstep(time - born - order * .13, 0, .8))

  const at = time => ({
    seconds: Math.max(0, time - born),
    /** Headings and captions by their order. */
    enter: order => enterAt(time, order),
    /** The line below the content. A new one rises again while the rest stays. */
    caption: renewed === undefined ? enterAt(time, 5) : smootherstep(time - renewed, 0, .8),
    arrival: i => arrivals[i] ? arrivalAt(time, arrivals[i]) : 0,
    value: i => valueAt(time, i),
    /** The value before the last change, if there was one. */
    former: i => before.values[i],
    /** What measure makes of all values, on its way to the next ones together with the i-th value. mix gets the state before, if it still counts. */
    glide: (measure, i = 0, mix = (from, to, share) => lerp(from ?? to, to, share)) => glideAt(time, measure, i, mix),
    light: i => lightAt(time, i),
    /** How much an entry is the chosen one. */
    chosen: i => chosenAt(time, i),
    range: rangeAt(time),
  })
  return { set, at, moves: time => time < last }
}
