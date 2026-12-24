/** Tasks in lanes that say who has to act. A task glides to its next lane, and the others close up. */
import { apart, blend, glowing, ground, ink, legible, ratings, soft } from './style.mjs'
import { alike, fit, heightOf, rise } from './text.mjs'

const gap = 24, padding = 18, head = 94, inner = 22, space = 12, highest = 176
/** A lower task has no room for its note. */
const roomy = 62
/** A task with this height has room for a second line. */
const high = 100
const least = 20

/** The lane and the place in it, for one task after the other. */
export function values({ board: { lanes, entries } }) {
  const counts = lanes.map(() => 0)
  return entries.flatMap(({ lane }) => {
    const i = lanes.indexOf(lane)
    return [i, counts[i]++]
  })
}

/** The tasks are in their lanes from the beginning. */
export const origins = values

/** The number of places that the fullest lane needs. */
const places = values => Math.max(...values.filter((_, i) => i % 2)) + 1

function layout({ board: { lanes } }, box, most) {
  const width = (box.width - gap * (lanes.length - 1)) / lanes.length
  return { width, pitch: Math.max(least + space / 2, Math.min(highest, (box.height - head - padding + space) / most)), leftOf: lane => box.x + lane * (width + gap) }
}

const placeOf = (box, { width, pitch, leftOf }, lane, slot) =>
  ({ x: leftOf(lane) + padding, y: box.y + head + slot * pitch, width: width - 2 * padding, height: pitch - Math.min(space, pitch * .2) })

export function areas(context, card, box) {
  const goals = values(card), measures = layout(card, box, places(goals))
  return card.board.entries.map((_, i) => {
    const { x, y, width, height } = placeOf(box, measures, goals[2 * i], goals[2 * i + 1])
    return { x: x - 8, y: y - 8, width: width + 16, height: height + 16 }
  })
}

function lane(context, title, count, colour, { x, y, width, height }, progress) {
  apart(context, () => {
    context.globalAlpha = progress
    const depth = context.createLinearGradient(0, y, 0, y + height)
    depth.addColorStop(0, colour + '26')
    depth.addColorStop(1, colour + '08')
    context.fillStyle = depth
    context.beginPath()
    context.roundRect(x, y, width, height, 24)
    context.fill()
    context.fillStyle = colour
    context.fillRect(x + padding, y, (width - 2 * padding) * progress, 6)
  })
  const amount = { lines: [String(count)], size: 38, weight: 600 }
  rise(context, title, { x: x + padding, y: y + 50 - heightOf(title) / 2, colour: legible(colour), progress })
  rise(context, amount, { x: x + width - padding, y: y + 50 - heightOf(amount) / 2, colour: soft, progress, align: 'right' })
}

/** All names have about the same size. Many lanes are narrow, so their titles take two lines. */
const titles = (context, lanes, width) => alike(context, lanes.map(text => ({ text, limits: {
  width: width - 2 * padding - 62, weight: 700, ...lanes.length > 3 ? { lines: 2, size: 32, least: 22 } : { size: 42, least: 24 },
} })))

function names(context, entries, { width, height }) {
  const hasNotes = height >= roomy && entries.some(({ note }) => note), isHigh = height > high
  const size = Math.max(least, Math.min(44, height * (hasNotes ? isHigh ? .25 : .34 : isHigh ? .3 : .5)))
  return alike(context, entries.map(({ text }) => ({ text, limits: { width: width - inner - 12, lines: isHigh ? 2 : 1, size, least: Math.max(least, size * .62), weight: 600 } })))
}

function task(context, { note, rating }, words, colour, { x, y, width, height }) {
  const mark = ratings[rating] ?? colour
  glowing(context, mark, 10, faint => {
    context.fillStyle = faint(blend([[mark, .2], [ground, .8]]))
    context.beginPath()
    context.roundRect(x, y, width, height, Math.min(16, height * .2))
    context.fill()
  })
  context.fillStyle = mark
  context.fillRect(x, y + height * .16, 6, height * .68)
  const remark = note && height >= roomy && fit(context, note, { width: width - inner - 12, size: Math.min(32, height * (height > high ? .2 : .27)), least, weight: 400 })
  const top = y + (height - heightOf(words) - (remark ? heightOf(remark) : 0)) / 2
  rise(context, words, { x: x + inner, y: top, colour: ink, progress: 1 })
  if (remark) rise(context, remark, { x: x + inner, y: top + heightOf(words), colour: rating ? legible(mark) : soft, progress: 1 })
}

export function paint(context, card, box, now) {
  const { lanes, entries } = card.board, goals = values(card), measures = layout(card, box, now.glide(places))
  const heads = titles(context, lanes, measures.width), words = names(context, entries, placeOf(box, measures, 0, 0))
  lanes.forEach((name, i) => {
    const count = entries.filter(entry => entry.lane === name).length
    lane(context, heads[i], count, card.accent, { x: measures.leftOf(i), y: box.y, width: measures.width, height: box.height }, now.enter(2 + i * .5))
  })
  /** Whoever is on the way passes in front of the others. */
  const distance = i => Math.abs(goals[2 * i] - now.value(2 * i))
  entries.map((_, i) => i).sort((a, b) => distance(a) - distance(b)).forEach(i => {
    const arrival = now.arrival(i)
    if (!arrival) return
    apart(context, () => {
      context.globalAlpha = arrival * now.light(i)
      context.translate(0, (1 - arrival) * 40)
      task(context, entries[i], words[i], card.accent, placeOf(box, measures, now.value(2 * i), now.value(2 * i + 1)))
    })
  })
}
