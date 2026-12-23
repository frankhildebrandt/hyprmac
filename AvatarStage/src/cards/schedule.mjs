/** A plan: names at the left, a bar for every period and a diamond for a single date. */
import { dayOf, today as wordForToday, ticks } from './dates.mjs'
import { apart, font, glowing, ink, soft } from './style.mjs'
import { alike, fit, heightOf, rise, widthOf } from './text.mjs'

const head = 40, foot = 62, gap = 50, tickSize = 32

function layout(context, { timeline: { entries, today } }, box) {
  const top = box.y + (today ? head : 0), height = Math.min(120, (box.y + box.height - foot - top) / entries.length), isHigh = height >= 100, size = Math.min(48, height * (isHigh ? .4 : .52))
  const names = alike(context, entries.map(({ text }) => ({ text, limits: { width: box.width * .3, size, least: size * .55, lines: isHigh ? 2 : 1, weight: 500 } })))
  const left = box.x + Math.max(...names.map(name => widthOf(context, name))) + gap
  return { top, height, names, left, width: box.x + box.width - left, bottom: top + height * entries.length }
}

export function areas(context, card, box) {
  const { top, height } = layout(context, card, box)
  return card.timeline.entries.map((_, i) => ({ x: box.x - 20, y: top + i * height + 3, width: box.width + 40, height: height - 6 }))
}

function scale(context, { top, left, width, bottom }, { goal, locale }, placeOf, progress) {
  context.font = font(tickSize, 500)
  const list = ticks(...goal, Math.max(2, Math.floor(width / 170)), locale)
  list.forEach(({ day, text }) => {
    const x = placeOf(day), half = context.measureText(text).width / 2
    if (x < left - 1 || x > left + width + 1) return
    context.fillStyle = 'rgba(157,180,198,.22)'
    context.fillRect(x - 1, top, 2, (bottom - top) * progress)
    rise(context, { lines: [text], size: tickSize, weight: 500 }, { x: Math.min(left + width - half, x), y: bottom + 18, colour: soft, progress, align: 'center' })
  })
}

function bar(context, { x, width, y, height, colour, openness }) {
  glowing(context, colour, 22 * (1 - openness), faint => {
    const paintwork = context.createLinearGradient(x, 0, x + width, 0)
    paintwork.addColorStop(0, faint(colour, 1 - .7 * openness))
    paintwork.addColorStop(1, faint(colour, .7 - .45 * openness))
    Object.assign(context, { fillStyle: paintwork, strokeStyle: faint(colour, .9), lineWidth: 3 })
    context.beginPath()
    context.roundRect(x, y, width, height, Math.min(height / 2, 16, width / 2))
    context.fill()
    if (openness) context.stroke()
  })
}

function diamond(context, x, y, radius, colour) {
  glowing(context, colour, 24, faint => {
    context.fillStyle = faint(colour)
    context.beginPath()
    for (const [dx, dy] of [[0, -1], [1, 0], [0, 1], [-1, 0]]) context.lineTo(x + dx * radius, y + dy * radius)
    context.fill()
  })
}

/** A line through all rows with the word for today above them. */
function marker(context, x, { top, bottom }, accent, progress, locale) {
  glowing(context, accent, 20, faint => {
    context.fillStyle = faint(accent, progress)
    context.fillRect(x - 2, top - 14, 4, (bottom - top + 14) * progress)
  })
  rise(context, { lines: [wordForToday(locale)], size: 30, weight: 700 }, { x, y: top - 52, colour: accent, progress, align: 'center' })
}

export function paint(context, card, box, now, { periods, span: [low, high], today, ...rest }) {
  const drawn = layout(context, card, box), { top, height, names, left, width } = drawn
  const placeOf = day => left + (day - low) / (high - low) * width, goalOf = day => left + (day - rest.goal[0]) / (rest.goal[1] - rest.goal[0]) * width
  scale(context, drawn, rest, placeOf, now.enter(2))
  card.timeline.entries.forEach(({ from: begin, to, note }, i) => {
    const arrival = now.arrival(i), middle = top + (i + .5) * height, { from, to: until, colour, openness } = periods[i]
    if (!arrival) return
    apart(context, () => {
      context.globalAlpha = Math.min(1, arrival * 2) * now.light(i)
      rise(context, names[i], { x: box.x, y: middle - heightOf(names[i]) / 2, colour: ink, progress: arrival })
      const x = placeOf(from), thick = Math.min(54, height * .56), wide = to ? Math.max(12, (placeOf(until) - x) * arrival) : thick * .55
      if (to) bar(context, { x, width: wide, y: middle - thick / 2, height: thick, colour, openness })
      else diamond(context, x, middle, thick * .55 * arrival, colour)
      if (!note) return
      const words = fit(context, note, { width: width * .4, size: Math.min(32, height * .4), least: 18, weight: 500 }), room = widthOf(context, words)
      // The side does not depend on a bar that still grows. */
      const end = to ? goalOf(dayOf(to, true)) : goalOf(dayOf(begin)) + thick * .55, isBefore = end + 20 + room > left + width
      rise(context, words, { x: isBefore ? Math.max(left + room, x - 20 - (to ? 0 : wide)) : Math.min(x + wide + 20, left + width - room), y: middle - heightOf(words) / 2, colour: soft, progress: arrival, align: isBefore ? 'right' : 'left', halo: '#0a1a27' })
    })
  })
  if (today) marker(context, placeOf(today), drawn, card.accent, now.enter(4), rest.locale)
}
