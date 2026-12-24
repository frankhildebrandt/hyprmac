/** A scale with round marks. While its values change, marks fade in and out instead of jumping to other numbers. */
import { MathUtils } from 'three'

const { smoothstep } = MathUtils
/** A mark that enters or leaves the scale at its end fades on this way. */
const edge = 26
/** Around the usual distance there is always a round one: 1, 2, 5, 10, 20 and so on. */
const steps = distance => [-1, 0, 1, 2].flatMap(more => [1, 2, 5].map(digit => digit * 10 ** (Math.floor(Math.log10(distance)) + more)))

/** The distance between the lowest and the highest value, or nothing if all are equal. */
export const spanOf = values => Math.max(...values) - Math.min(...values)

/** Values lie between from and to. The marks also reach the margin beyond them, and are at least room apart. span is the least distance that the scale shows. */
export function scaleOf(values, from, to, room, { margin = 0, span: least = 0 } = {}) {
  const low = Math.min(...values), high = Math.max(...values), span = Math.max(high - low, least) || Math.abs(high) * .1 || 1
  const middle = (low + high) / 2, perUnit = (to - from) / span, at = value => (from + to) / 2 + (value - middle) * perUnit
  const ends = [from - Math.sign(perUnit) * margin, to + Math.sign(perUnit) * margin].map(place => middle + (place - (from + to) / 2) / perUnit)
  const isOpen = step => smoothstep(step * Math.abs(perUnit), room, room * 1.03)

  /** Every step counts as far as the next finer one is still too narrow. A mark of several steps adds up their shares. */
  function marks() {
    const found = new Map()
    steps(room / Math.abs(perUnit)).forEach((step, i, all) => {
      const share = isOpen(step) - (i ? isOpen(all[i - 1]) : 0)
      if (share <= 0) return
      for (let k = Math.ceil(ends[0] / step); k <= ends[1] / step; k++) {
        const value = Number((k * step).toPrecision(12))
        found.set(value, (found.get(value) ?? 0) + share)
      }
    })
    const fade = value => margin ? smoothstep(Math.min(value - ends[0], ends[1] - value) * Math.abs(perUnit), 0, edge) : 1
    return [...found].map(([value, share]) => ({ value, share: share * fade(value), place: at(value) })).filter(({ share }) => share > 0)
  }
  return { at, marks }
}
