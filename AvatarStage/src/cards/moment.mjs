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

/** WebKit paints a gradient white if it is almost transparent. The first moment of an entrance is therefore still empty. */
const visible = share => share < .001 ? 0 : share

export function moment() {
  let values = [], count = 0, focus = 0, arrivals = [], changed = 0, born, last = 0
  let caption, renewed
  let before = { values: [], range: extremes([]), chosen: [] }

  /** The time between two entries. Many of them hurry, so that the last one does not come too late. */
  const rhythm = many => Math.min(stagger, slowest / Math.max(1, many))

  const settling = (time, i) => smootherstep(time - changed - Math.min(i, latest) * .06, 0, counting)
  const valueAt = (time, i) => lerp(before.values[i] ?? 0, values[i] ?? 0, settling(time, i))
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
    /** How much of the way from the former to the new value is done. */
    settled: i => settling(time, i),
    light: i => lightAt(time, i),
    /** How much an entry is the chosen one. */
    chosen: i => chosenAt(time, i),
    range: rangeAt(time),
  })
  return { set, at, moves: time => time < last }
}
