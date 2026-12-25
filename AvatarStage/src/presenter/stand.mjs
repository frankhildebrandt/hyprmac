/**
 * Where a recorded person belongs on the stage. The outline tells where the head begins, how far down the person
 * reaches and where the head is from left to right, all as shares of the picture. Units of the result are metres.
 */

/** From the lower end of the person, which the desk hides, to the top of the head. */
const seated = { from: .56, to: 1.46 }
/** As tall as the usual figure. */
const standing = { from: 0, to: 1.5 }
/** The desk hides this much above the lower end. Beside it an arm fades out there instead of ending in a straight line. */
const hidden = .07

/**
 * x and y are the middle and the lower edge of the picture. The head is above the mark. fade holds the shares of the
 * picture from below between which the person appears.
 */
export function stand({ top, bottom, center, hasDesk, aspect }) {
  const { from, to } = hasDesk ? seated : standing
  const height = (to - from) / (bottom - top), width = aspect * height
  const end = 1 - bottom, fade = hasDesk ? [end, end + hidden / height] : [-1, 0]
  return { hasDesk, x: (.5 - center) * width, y: from - end * height, width, height, fade }
}
