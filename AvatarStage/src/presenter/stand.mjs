/**
 * Where a recorded person belongs on the stage. The outline tells where the head begins, how far down the person
 * reaches and where the head is from left to right, all as shares of the picture. Units of the result are metres.
 */

/** From the lower end of the person, which the desk hides, to the top of the head. */
const seated = { from: .56, to: 1.46 }
/** As tall as the usual figure. */
const standing = { from: 0, to: 1.5 }

/** x and y are the middle and the lower edge of the picture. The head is above the mark. */
export function stand({ top, bottom, center, hasDesk, aspect }) {
  const { from, to } = hasDesk ? seated : standing
  const height = (to - from) / (bottom - top), width = aspect * height
  return { hasDesk, x: (.5 - center) * width, y: from - (1 - bottom) * height, width, height }
}
