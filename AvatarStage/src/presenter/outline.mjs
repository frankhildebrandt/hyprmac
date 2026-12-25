/**
 * Finds the head in a small picture of how opaque every point is. The live person always reaches the lower edge, so the
 * highest point and the middle of the head are enough. All results are shares of the picture from the upper left.
 */

const opaque = 127
/** A head is at least this share of the picture wide. The arm of a microphone above it is not. */
const least = 1 / 16

/** values holds one number for each point, row by row from the top. Nobody in the picture gives no answer. */
export function outlineOf({ width, values }) {
  const height = values.length / width
  const rows = Array.from({ length: height }, (_, y) => {
    const row = values.subarray(y * width, (y + 1) * width)
    return [...row.keys()].filter(x => row[x] > opaque)
  })
  const first = rows.findIndex(row => row.length >= least * width)
  if (first < 0) return undefined
  const head = rows.slice(first, first + Math.ceil((height - first) / 5)).flat()
  return { top: first / height, center: (head.reduce((sum, x) => sum + x, 0) / head.length + .5) / width }
}

const middle = numbers => numbers.toSorted((a, b) => a - b)[numbers.length >> 1]

/** The usual place in several pictures. */
export const usual = outlines => ({ top: middle(outlines.map(({ top }) => top)), center: middle(outlines.map(({ center }) => center)) })
