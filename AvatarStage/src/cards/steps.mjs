/** The parts of a job one below the other. A line between them fills as the work goes on. */
import { seal } from './rating.mjs'
import { apart, densest, glowing, ink, ratings, soft } from './style.mjs'
import { fit, heightOf, rise } from './text.mjs'

const progressOf = { open: 0, active: .5, done: 1, failed: 1 }

/** The progress of every step, followed by whether it has failed. */
export const values = ({ steps }) => [...steps.map(step => progressOf[step.state]), ...steps.map(step => Number(step.state === 'failed'))]

/** A step in progress breathes, so its card is never finished. */
export const pace = ({ steps }) => steps.some(step => step.state === 'active') ? 12 : undefined

function rows({ steps }, box) {
  const height = Math.min(220, box.height / steps.length)
  return steps.map((step, i) => ({ ...step, x: box.x, y: box.y + i * height, width: box.width, height }))
}
export const areas = (context, card, box) =>
  rows(card, box).map(({ x, y, width, height }) => ({ x: x - 24, y: y + 4, width: width + 48, height: height - 8 }))

function rail(context, x, from, to, share, colour) {
  Object.assign(context, { fillStyle: soft + '30' })
  context.fillRect(x - 3, from, 6, to - from)
  context.fillStyle = colour
  context.fillRect(x - 3, from, 6, (to - from) * share)
}

/** The ring of a step that has not ended. While it is active, a part of it fills and breathes. */
function ring(context, place, radius, colour, share, breath) {
  Object.assign(context, { lineWidth: radius * .2, strokeStyle: soft + '80' })
  context.beginPath()
  context.arc(...place, radius * .9, 0, 7)
  context.stroke()
  if (!share) return
  glowing(context, colour, 20 + 30 * breath, faint => {
    context.fillStyle = faint(colour)
    context.strokeStyle = faint(colour)
    context.beginPath()
    context.arc(...place, radius * .9, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * share)
    context.stroke()
    context.beginPath()
    context.arc(...place, radius * (.3 + .16 * breath) * share, 0, 7)
    context.fill()
  })
}

export function paint(context, card, box, now) {
  const list = rows(card, box), breath = .5 - .5 * Math.cos(now.seconds * 2.6)
  list.forEach(({ text, note, state, x, y, width, height }, i) => {
    const arrival = now.arrival(i), done = now.value(i), hasFailed = state === 'failed'
    /** A step that is tried again leaves with the sign of its failure. If it is done at once, that one goes before the tick comes. */
    const failure = now.value(list.length + i), isBad = hasFailed || failure > (state === 'done' ? .5 : 0)
    const drawn = state === 'done' ? Math.abs(failure * 2 - 1) : 1
    if (!arrival) return
    const radius = Math.min(46, height * .25), indent = radius * 3.4, place = [x + radius, y + height / 2], next = list[i + 1]
    apart(context, () => {
      context.globalAlpha = arrival
      if (next) rail(context, place[0], place[1] + radius * 1.25, next.y + height / 2 - radius * 1.25, Math.max(0, done * 2 - 1), isBad ? ratings.bad : ratings.good)
      context.globalAlpha = arrival * now.light(i)
      const ended = Math.max(0, done * 2 - 1)
      if (ended < 1) ring(context, place, radius, card.accent, Math.min(1, done * 2), breath)
      seal(context, isBad ? 'bad' : 'good', place, radius, ended * drawn)
      const size = Math.min(76, height * (height > densest ? .46 : .58)), end = x + width
      const remark = note && fit(context, note, { width: width * .28, size: size * .8, weight: 500 })
      const room = width - indent - (remark ? context.measureText(remark.lines[0]).width + 50 : 0)
      const words = fit(context, text, { width: room, lines: height > 110 ? 2 : 1, size, least: size * .55, weight: state === 'active' ? 700 : 500 })
      rise(context, words, { x: x + indent, y: place[1] - heightOf(words) / 2, colour: state === 'open' ? soft : ink, progress: arrival })
      if (remark) rise(context, remark, { x: end, y: place[1] - heightOf(remark) / 2, colour: hasFailed ? ratings.bad : soft, progress: arrival, align: 'right' })
    })
  })
}
