/** The words of somebody else. The last line names the person if it begins with a dash. */
import { apart, font } from './style.mjs'
import { fit, heightOf } from './text.mjs'

const gap = 44, markSize = 300

/** The words and the person who said them. Without a dash everything belongs to the words. */
export function credited(text) {
  const [, words, author] = text.match(/^(.+)\n\s*([—–]\s*[^\n]+)$/s) ?? [, text]
  return { words, author }
}

export const authorOf = (context, author, { width, size }) => fit(context, author, { width, lines: 2, size: Math.min(58, size * .5), least: 34, weight: 400 })
export const roomFor = author => author ? heightOf(author) + gap : 0

/** The height of the quotation mark above the words. */
export const markHeight = 120

/** The mark swings into its place while the words arrive. */
export function paintMark(context, { x, y, colour, progress }) {
  if (!progress) return
  apart(context, () => {
    context.globalAlpha *= progress * .8
    Object.assign(context, { fillStyle: colour, font: font(markSize, 700), textAlign: 'left', textBaseline: 'alphabetic' })
    context.fillText('“', x - markSize * .04, y + markSize * .72 - (1 - progress) * 60)
  })
}
