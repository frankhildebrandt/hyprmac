/** The common look of all cards, in pixels of a card with 1920 by 1080. */
export const width = 1920, height = 1080, margin = 130
export const ink = '#f3f9fd', soft = '#9db4c6', accent = '#46d6ff'
const further = ['#ff9f55', '#9a86ff', '#4fe3aa', '#ffd267', '#ff7596', '#74b9ff', '#c5ef7c']

/** The colour of an entry in a chart whose entries differ by colour. */
export const colourOf = (i, first) => i % 8 ? further[i % 8 - 1] : first

export const font = (size, weight = 400) => `${weight} ${Math.round(size)}px ui-sans-serif, system-ui, sans-serif`
export const mono = size => `500 ${Math.round(size * 10) / 10}px ui-monospace, Menlo, monospace`

/** Low lines stand closer together so that their words stay large. */
export const densest = 90

/** Draw with changed settings and restore them afterwards. */
export function apart(context, paint) {
  context.save()
  paint()
  context.restore()
}

const channels = colour => [1, 3, 5].map(i => parseInt(colour.slice(i, i + 2), 16))

/** A mixture of colours, each with its share of 1. */
export const blend = parts => '#' + [0, 1, 2].map(i =>
  Math.min(255, Math.round(parts.reduce((sum, [colour, share]) => sum + channels(colour)[i] * share, 0))).toString(16).padStart(2, '0')).join('')

const faded = (colour, share) => share >= 1 ? colour : `color-mix(in srgb, ${colour} ${100 * share}%, transparent)`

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
    context.shadowBlur = blur * context.getTransform().a
    paint((colour, share = 1) => faded(colour, opacity * share))
  })
}
