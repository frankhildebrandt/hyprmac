/** Events along a line, in turns above and below it. They stand at their dates as long as their words have room. */
import { dayOf, nameOf, today as wordForToday } from './dates.mjs'
import { separate } from './separate.mjs'
import { apart, glowing, ink, soft } from './style.mjs'
import { alike, fit, heightOf, leading, rise, widthOf } from './text.mjs'

const stem = 60, radius = 15, distance = .86, breadth = 1.3
/** The sizes of the date and the note beside that of the name. */
const small = .74, slight = .7

/** The date, the name and the note of every event. */
function blocksOf(context, { timeline: { entries } }, { height }, width, locale) {
  const lines = height > 560 ? 3 : height > 340 ? 2 : 1, size = Math.min(50, (height / 2 - stem - 14) / (leading * (lines + small + slight)))
  const names = alike(context, entries.map(({ text }) => ({ text, limits: { width, size, least: Math.min(22, size), lines, weight: 600 } })))
  return entries.map(({ from, note }, i) => ({
    date: fit(context, nameOf(from, locale, 'short'), { width, size: size * small, least: Math.min(18, size * small), weight: 700 }), name: names[i],
    note: note && fit(context, note, { width, size: size * slight, least: Math.min(18, size * slight), weight: 500 }),
  }))
}

/** Every event with its point on the line and its words, which stay inside the box. */
function layout(context, card, box, [low, high], days, locale) {
  const size = box.width / days.length, order = days.map((_, i) => i).sort((a, b) => days[a] - days[b])
  const blocks = blocksOf(context, card, box, Math.min(620, box.width, size * breadth), locale)
  const wish = i => box.x + (days[i] - low) / (high - low) * box.width, middle = box.y + box.height / 2
  const points = separate(order.map(i => ({ wish: wish(i), size: size * distance })), box.x, box.x + box.width)
  const places = []
  order.forEach((i, k) => {
    const words = Object.values(blocks[i]).filter(Boolean), isAbove = k % 2 === 0
    const width = Math.max(...words.map(block => widthOf(context, block))), height = words.reduce((sum, block) => sum + heightOf(block), 0)
    const x = Math.min(box.x + box.width - width / 2, Math.max(box.x + width / 2, points[k]))
    places[i] = { ...blocks[i], point: points[k], x, y: isAbove ? middle - stem - 14 - height : middle + stem + 8, width, height, isAbove }
  })
  return places
}

/** A frame holds the words and ends before the line. */
export function areas(context, card, box, span) {
  const middle = box.y + box.height / 2, near = radius * 2, room = 24
  return layout(context, card, box, span, card.timeline.entries.map(({ from }) => dayOf(from))).map(({ x, y, width, height, isAbove }) => {
    const top = isAbove ? Math.max(box.y, y - room) : middle + near, bottom = isAbove ? middle - near : Math.min(box.y + box.height, y + height + room)
    return { x: x - width / 2 - room, y: top, width: width + room * 2, height: bottom - top }
  })
}

/** Between two events the line goes at the pace of the calendar, although their distance is not true to scale. */
function placeOfToday(today, box, days, places, end) {
  const known = days.map((day, i) => [day, places[i].point]).sort((a, b) => a[0] - b[0])
  const next = known.findIndex(([day]) => day >= today)
  if (next === 0) return box.x + 10
  if (next < 0) return today < end ? known.at(-1)[1] : box.x + box.width - 10
  const [[from, left], [to, right]] = [known[next - 1], known[next]]
  return left + (today - from) / (to - from || 1) * (right - left)
}

function point(context, [x, y], size, colour, openness) {
  glowing(context, colour, 28, faint => {
    context.beginPath()
    context.arc(x, y, size, 0, 7)
    context.fillStyle = '#0a1a27'
    context.fill()
    Object.assign(context, { fillStyle: faint(colour, 1 - openness), strokeStyle: faint(colour), lineWidth: 6 })
    context.fill()
    context.stroke()
  })
}

/** Two events that change places also change the side of the line. Close to that moment they are out of sight. */
function apartFrom(periods, i) {
  const between = (k, key) => periods[i][key] - periods[k][key]
  return Math.min(1, ...periods.map((_, k) => {
    const [before, after] = [between(k, 'former'), between(k, 'goal')]
    return before * after < 0 ? Math.abs(between(k, 'from')) / (.4 * Math.min(Math.abs(before), Math.abs(after))) : 1
  }))
}

export function paint(context, card, box, now, { periods, span, today, locale }) {
  const { accent } = card, days = periods.map(({ from }) => from), places = layout(context, card, box, span, days, locale), y = box.y + box.height / 2
  const until = today ? placeOfToday(today, box, days, places, Math.max(...card.timeline.entries.map(entry => dayOf(entry.from, true)))) : box.x + box.width, progress = now.enter(1)
  context.fillStyle = soft + '50'
  context.fillRect(box.x, y - 3, box.width * progress, 6)
  glowing(context, accent, 24, faint => {
    context.fillStyle = faint(accent)
    context.fillRect(box.x, y - 4, (until - box.x) * progress, 8)
  })
  places.forEach((place, i) => {
    const arrival = now.arrival(i), { colour, openness } = periods[i]
    if (!arrival) return
    apart(context, () => {
      context.globalAlpha = arrival * now.light(i) * apartFrom(periods, i)
      context.fillStyle = soft + '70'
      context.fillRect(place.point - 1.5, place.isAbove ? y - stem * arrival : y, 3, stem * arrival)
      point(context, [place.point, y], radius * arrival, colour, openness)
      let top = place.y
      for (const [block, tone] of [[place.date, colour], [place.name, ink], [place.note, soft]]) {
        if (!block) continue
        rise(context, block, { x: place.x, y: top, colour: tone, progress: arrival, align: 'center' })
        top += heightOf(block)
      }
    })
  })
  if (today) rise(context, { lines: [wordForToday(locale)], size: 28, weight: 700 }, { x: Math.min(box.x + box.width - 40, Math.max(box.x + 40, until)), y: y + 16, colour: accent, progress: now.enter(4), align: 'center', halo: '#0a1a27' })
}
