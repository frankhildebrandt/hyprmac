/** The common look of all cards, in pixels of a card with 1920 by 1080. */
import { contrast, faded, readable } from './colour.mjs'
import { hologram } from './palette.mjs'

export { blend, faded } from './colour.mjs'

export const width = 1920, height = 1080, margin = 130

/** The look of the card that is just being painted. A design replaces these values for that long. */
export let { ink, soft, accent, further, ground, low, ratings, code, glow, typeface, boldface, background, logo, footer } = hologram

const wear = look => ({ ink, soft, accent, further, ground, low, ratings, code, glow, typeface, boldface, background, logo, footer } = look)

/** Paint or measure in the look of a company, or in the usual one without an outfit. */
export function dressed(outfit = hologram, paint) {
  wear(outfit)
  try { return paint() } finally { wear(hologram) }
}

/** The colour of an entry in a chart whose entries differ by colour. */
export const colourOf = (i, first) => i % 8 ? further[i % 8 - 1] : first

/** The better of a dark and a light text on a surface of this colour. */
export const over = colour => ['#04202c', '#ffffff'].reduce((best, next) => contrast(next, colour) > contrast(best, colour) ? next : best)

/** A colour for words in front of the background. */
export const legible = colour => readable(colour, ground, 3)

export const font = (size, weight = 400) => `${weight} ${Math.round(size)}px ${weight < 600 ? typeface : boldface}`
export const mono = size => `500 ${Math.round(size * 10) / 10}px ui-monospace, Menlo, monospace`

/** Low lines stand closer together so that their words stay large. */
export const densest = 90

/** Draw with changed settings and restore them afterwards. */
export function apart(context, paint) {
  context.save()
  paint()
  context.restore()
}

/**
 * A soft light around everything that paint draws. WebKit ignores the opacity of the context as soon as
 * there is a shadow. Therefore paint gets a function that puts it into a colour, together with a share of its own.
 * A shadow also does not grow with the drawing by itself.
 */
export function glowing(context, colour, blur, paint) {
  apart(context, () => {
    const opacity = context.globalAlpha
    context.globalAlpha = 1
    context.shadowColor = colour
    context.shadowBlur = blur * glow * context.getTransform().a
    paint((colour, share = 1) => faded(colour, opacity * share))
  })
}

/** A disc in its own light. Its fill can have another colour and a share of the opacity. */
export function disc(context, [x, y], radius, colour, blur, fill = colour, share = 1) {
  glowing(context, colour, blur, faint => {
    context.fillStyle = faint(fill, share)
    context.beginPath()
    context.arc(x, y, radius, 0, 7)
    context.fill()
  })
}
