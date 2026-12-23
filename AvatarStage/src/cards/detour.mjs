/** Links of a folded chain that skip boxes or lead back. They run between the lines of the chain. */
import { corners } from './route.mjs'

/** cell gives the line and the place of a rank. The answer holds the drawn way for every way of the graph. */
export function detours(ways, cell, { size: { width, height }, step, pitch, first, edge }, { across, down, tip }) {
  const distance = (pitch - height - 24) / Math.max(1, ways.length), last = first + (across - 1) * step
  return new Map(ways.map((way, k) => {
    const [from, to] = [cell(way[0].rank), cell(way.at(-1).rank)], shift = (.18 + .07 * (k % 4)) * width
    /** The middle between a line and the next one, with a lane for every way. */
    const lane = line => edge + (line + 1) * pitch + (k - (ways.length - 1) / 2) * distance
    const same = from.line < down - 1 ? from.line : from.line - 1
    const [out, back] = from.line === to.line ? [same, same] : from.line < to.line ? [from.line, to.line - 1] : [from.line - 1, to.line]
    const edgeOf = ({ y, line }, gutter) => y + (gutter < line ? -1 : 1) * height / 2
    const start = from.x + shift, end = to.x - shift, reached = edgeOf(to, back) + (back < to.line ? -tip : tip)
    const beside = to.x + (to.x + step / 2 < last ? step / 2 : -step / 2)
    const between = out === back ? [] : [[beside, lane(out)], [beside, lane(back)]]
    return [way, corners([[start, edgeOf(from, out)], [start, lane(out)], ...between, [end, lane(back)], [end, reached]])]
  }))
}
