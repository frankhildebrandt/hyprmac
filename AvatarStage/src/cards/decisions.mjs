/** Questions that somebody has to answer. The answer takes the place of the proposal, and a tick that of the number. */
import { MathUtils } from 'three'
import { seal } from './rating.mjs'
import { apart, font, glowing, ink, legible, over, ratings, soft } from './style.mjs'
import { alike, fit, heightOf, rise } from './text.mjs'

const { clamp } = MathUtils
/** The share of the width for proposals and answers. */
const side = .34, gap = 56, padding = 30

/** How far every decision has been made. */
export const values = ({ decisions }) => decisions.map(({ answer }) => Number(answer !== undefined))

function rows({ decisions }, box) {
  const height = Math.min(230, box.height / decisions.length)
  return decisions.map((decision, i) => ({ ...decision, x: box.x, y: box.y + i * height, width: box.width, height }))
}
export const areas = (context, card, box) =>
  rows(card, box).map(({ x, y, width, height }) => ({ x: x - 24, y: y + 4, width: width + 48, height: height - 8 }))

/** The questions share one size and so do the notes below them. */
function wording(context, list, width) {
  const block = (key, { size, least, ...more }) => {
    const given = list.filter(entry => entry[key]), words = alike(context, given.map(entry =>
      ({ text: entry[key], limits: { width, size: entry.height * size, least: entry.height * least, ...more } })))
    return entry => words[given.indexOf(entry)]
  }
  const hasNotes = list.some(({ note }) => note), high = list[0].height > 170 ? 2 : 1
  const question = block('text', { size: hasNotes ? .29 : .34, least: .2, lines: hasNotes ? high : 2, weight: 600 })
  const note = block('note', { size: .21, least: .17, lines: 1, weight: 400 })
  return list.map(entry => ({ question: question(entry), note: note(entry) }))
}

function number(context, text, place, radius, colour, progress) {
  if (!progress) return
  apart(context, () => {
    context.globalAlpha *= progress
    glowing(context, colour, 30, faint => {
      context.fillStyle = faint(colour)
      context.beginPath()
      context.arc(...place, radius, 0, 7)
      context.fill()
    })
    Object.assign(context, { fillStyle: over(colour), font: font(radius * 1.05, 700), textAlign: 'center', textBaseline: 'middle' })
    context.fillText(text, place[0], place[1] + radius * .05)
  })
}

/** An empty frame waits for an answer. A made decision fills it. */
function reply(context, { proposal, answer }, colour, { x, y, width, height }, done, progress) {
  const frame = () => {
    context.beginPath()
    context.roundRect(x, y, width, height, Math.min(26, height * .22))
  }
  apart(context, () => {
    Object.assign(context, { strokeStyle: colour, lineWidth: 4 })
    if (!proposal && !done) context.setLineDash([14, 12])
    const alpha = context.globalAlpha
    context.globalAlpha = alpha * (1 - done) * progress
    frame()
    context.stroke()
    context.globalAlpha = alpha * done
    context.fillStyle = ratings.good
    frame()
    context.fill()
  })
  const words = (text, colour, opacity) => {
    if (!text || !opacity) return
    const block = fit(context, text, { width: width - 2 * padding, lines: 2, size: height * .33, least: height * .2, weight: 600 })
    rise(context, block, { x: x + width / 2, y: y + (height - heightOf(block)) / 2, colour, progress, opacity, align: 'center' })
  }
  words(proposal, legible(colour), clamp(1 - 2 * done, 0, 1))
  words(answer, over(ratings.good), clamp(2 * done - 1, 0, 1))
}

export function paint(context, card, box, now) {
  const list = rows(card, box), radius = Math.min(46, list[0].height * .24), indent = radius * 3
  const wide = box.width * side, texts = wording(context, list, box.width - indent - gap - wide)
  list.forEach((entry, i) => {
    const arrival = now.arrival(i), done = now.value(i), { x, y, height } = entry, middle = y + height / 2
    if (!arrival) return
    apart(context, () => {
      context.globalAlpha = arrival * now.light(i)
      const place = [x + radius, middle], { question, note } = texts[i]
      number(context, String(i + 1), place, radius, card.accent, clamp(1 - 2 * done, 0, 1))
      seal(context, 'good', place, radius, clamp(2 * done - 1, 0, 1))
      const top = middle - (heightOf(question) + (note ? heightOf(note) : 0)) / 2
      rise(context, question, { x: x + indent, y: top, colour: ink, progress: arrival })
      if (note) rise(context, note, { x: x + indent, y: top + heightOf(question), colour: soft, progress: arrival })
      const high = Math.min(130, height * .72)
      reply(context, entry, card.accent, { x: x + box.width - wide, y: middle - high / 2, width: wide, height: high }, done, arrival)
    })
  })
}
