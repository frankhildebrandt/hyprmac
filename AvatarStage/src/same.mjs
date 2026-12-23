/** The same values make the same text, whatever the order of their fields. */
const textOf = value => JSON.stringify(value, (_, part) =>
  part?.constructor === Object ? Object.fromEntries(Object.entries(part).sort(([a], [b]) => a < b ? -1 : 1)) : part)

/** Every state brings all of its parts. This tells whether one of them has really changed. */
export const isSame = (a, b) => textOf(a) === textOf(b)
