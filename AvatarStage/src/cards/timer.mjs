/** A countdown with a line that runs out. The last seconds turn warm, the end glows. */
import { Color, MathUtils } from 'three'
import { font, glowing, ink } from './style.mjs'

const { clamp, smoothstep } = MathUtils
const last = 10, warm = '#ff9f55'

/** Every started second still counts. */
export function clock(remaining) {
  const whole = Math.max(0, Math.ceil(remaining - 1e-6)), pad = value => String(value).padStart(2, '0')
  const [hours, minutes, seconds] = [Math.floor(whole / 3600), Math.floor(whole / 60) % 60, whole % 60]
  return hours ? [hours, pad(minutes), pad(seconds)].join(':') : [minutes, pad(seconds)].join(':')
}

export const areas = () => []

/** A soft beat with every second of the end, and one long glow when it is over. */
function beat(remaining) {
  if (remaining > last) return 0
  return remaining > 0 ? smoothstep(remaining % 1, .55, 1) * .6 : 1 - smoothstep(-remaining, .5, 4) * .7
}

export function paint(context, { timer, accent }, box, now) {
  const remaining = now.remaining ?? timer.seconds, progress = now.enter(1), strength = beat(remaining)
  const colour = '#' + new Color(accent).lerp(new Color(warm), 1 - smoothstep(remaining, last - 1, last)).getHexString()
  const text = clock(remaining), middle = box.x + box.width / 2, line = box.y + box.height - 40
  let size = Math.min(480, box.height * .86)
  context.font = font(size, 700)
  size *= Math.min(1, box.width * .92 / context.measureText(text.replace(/\d/g, '0')).width)
  glowing(context, colour, 40 + 90 * strength, () => {
    context.globalAlpha = progress
    context.fillStyle = strength ? colour : ink
    digits(context, text, middle, (box.y + line) / 2 - 10 + size * .36, size * (1 + .03 * strength))
  })
  const share = clamp(remaining / timer.seconds, 0, 1) * progress
  context.fillStyle = colour + '30'
  context.fillRect(box.x, line, box.width * progress, 12)
  glowing(context, colour, 26, () => {
    context.fillStyle = colour
    context.fillRect(box.x, line, box.width * share, 12)
  })
}

/** Every digit has the same width, so that the clock does not tremble. */
function digits(context, text, middle, y, size) {
  context.font = font(size, 700)
  context.textAlign = 'center'
  context.textBaseline = 'alphabetic'
  const wide = context.measureText('0').width, widths = [...text].map(letter => letter === ':' ? wide * .5 : wide)
  let x = middle - widths.reduce((a, b) => a + b, 0) / 2
  ;[...text].forEach((letter, i) => {
    context.fillText(letter, x + widths[i] / 2, letter === ':' ? y - size * .05 : y)
    x += widths[i]
  })
}
