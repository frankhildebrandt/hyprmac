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

const faded = (colour, share) => share >= 1 ? colour : `color-mix(in srgb, ${colour} ${100 * share}%, transparent)`

/**
 * A soft light around everything that paint draws. WebKit ignores the opacity of the context as soon as
 * there is a shadow. Therefore paint gets a function that puts it into a colour, together with a share of its own.
 */
export function glowing(context, colour, blur, paint) {
  apart(context, () => {
    const opacity = context.globalAlpha
    context.globalAlpha = 1
    context.shadowColor = colour
    context.shadowBlur = blur
    paint((colour, share = 1) => faded(colour, opacity * share))
  })
}
