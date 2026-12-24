/** Mix colours and compare how well they can be told apart. Colours have six digits. */
const channels = colour => [1, 3, 5].map(i => parseInt(colour.slice(i, i + 2), 16))

/** A mixture of colours, each with its share of 1. */
export const blend = parts => '#' + [0, 1, 2].map(i =>
  Math.min(255, Math.round(parts.reduce((sum, [colour, share]) => sum + channels(colour)[i] * share, 0))).toString(16).padStart(2, '0')).join('')

export const faded = (colour, share) => share >= 1 ? colour : `color-mix(in srgb, ${colour} ${100 * share}%, transparent)`

/** The brightness that people see, from 0 to 1. */
export const luminance = colour => {
  const [r, g, b] = channels(colour).map(value => value / 255).map(value => value <= .04045 ? value / 12.92 : ((value + .055) / 1.055) ** 2.4)
  return .2126 * r + .7152 * g + .0722 * b
}

/** From 1 for the same colour to 21 for black on white, as in the guidelines for accessible pages. */
export function contrast(one, other) {
  const [low, high] = [luminance(one), luminance(other)].sort((a, b) => a - b)
  return (high + .05) / (low + .05)
}

/** The colour itself, or as close to it as readers of small text can bear on this ground. */
export function readable(colour, ground, least) {
  const goal = luminance(ground) > .18 ? '#000000' : '#ffffff'
  let share = 0, now = colour
  while (contrast(now, ground) < least && share < 1) now = blend([[colour, 1 - (share += .05)], [goal, share]])
  return now
}
