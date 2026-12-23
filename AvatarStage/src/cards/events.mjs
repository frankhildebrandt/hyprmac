/** Events along a line, in turns above and below it. They stand at their dates as long as their words have room. */
import { MathUtils } from 'three'
import { nameOf, today as wordForToday } from './dates.mjs'
import { separate } from './separate.mjs'
import { apart, glowing, ground, ink, legible, soft } from './style.mjs'
import { alike, fit, heightOf, leading, rise, widthOf } from './text.mjs'

const { lerp } = MathUtils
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

/** The rank and the point on the line of every event. The points keep their distance. */
function spotsOf({ from, span: [low, high] }, box) {
  const size = box.width / from.length * distance, order = from.map((_, i) => i).sort((a, b) => from[a] - from[b])
  const points = separate(order.map(i => ({ wish: box.x + (from[i] - low) / (high - low) * box.width, size })), box.x, box.x + box.width)
  return from.map((_, i) => ({ rank: order.indexOf(i), point: points[order.indexOf(i)], opacity: 1 }))
}

/** An event glides as long as it keeps its rank. Otherwise it leaves and comes back at its new place, so that no event passes another one. */
const moved = (from, to, share) => to.map((spot, i) => {
  const last = from?.[i] ?? spot
  if (last.rank === spot.rank) return { ...spot, point: lerp(last.point, spot.point, share), opacity: lerp(last.opacity, 1, share) }
  return share < .5 ? { ...last, opacity: last.opacity * Math.max(0, 1 - 4 * share) } : { ...spot, opacity: Math.max(0, 4 * share - 3) }
})

/** The words of every event at its point. They stay inside the box. */
function layout(context, card, box, spots, locale) {
  const blocks = blocksOf(context, card, box, Math.min(620, box.width, box.width / spots.length * breadth), locale), middle = box.y + box.height / 2
  return spots.map(({ rank, point, opacity }, i) => {
    const words = Object.values(blocks[i]).filter(Boolean), isAbove = rank % 2 === 0
    const width = Math.max(...words.map(block => widthOf(context, block))), height = words.reduce((sum, block) => sum + heightOf(block), 0)
    const x = Math.min(box.x + box.width - width / 2, Math.max(box.x + width / 2, point))
    return { ...blocks[i], point, opacity, x, y: isAbove ? middle - stem - 14 - height : middle + stem + 8, width, height, isAbove }
  })
}

/** A frame holds the words and ends before the line. */
export function areas(context, card, box, days) {
  const middle = box.y + box.height / 2, near = radius * 2, room = 24
  return layout(context, card, box, spotsOf(days, box)).map(({ x, y, width, height, isAbove }) => {
    const top = isAbove ? Math.max(box.y, y - room) : middle + near, bottom = isAbove ? middle - near : Math.min(box.y + box.height, y + height + room)
    return { x: x - width / 2 - room, y: top, width: width + room * 2, height: bottom - top }
  })
}

/** Between two events the line goes at the pace of the calendar, although their distance is not true to scale. */
function placeOfToday(days, box) {
  const { from, to, today } = days, spots = spotsOf(days, box)
  if (!today) return box.x + box.width
  const known = from.map((day, i) => [day, spots[i].point]).sort((a, b) => a[0] - b[0])
  const next = known.findIndex(([day]) => day >= today)
  if (next === 0) return box.x + 10
  if (next < 0) return today < Math.max(...to) ? known.at(-1)[1] : box.x + box.width - 10
  const [[before, left], [after, right]] = [known[next - 1], known[next]]
  return left + (today - before) / (after - before || 1) * (right - left)
}

function point(context, [x, y], size, colour, openness) {
  glowing(context, colour, 28, faint => {
    context.beginPath()
    context.arc(x, y, size, 0, 7)
    context.fillStyle = faint(ground)
    context.fill()
    Object.assign(context, { fillStyle: faint(colour, 1 - openness), strokeStyle: faint(colour), lineWidth: 6 })
    context.fill()
    context.stroke()
  })
}

export function paint(context, card, box, now, { days: { today }, glide, looks, locale }) {
  const { accent } = card, places = layout(context, card, box, glide(days => spotsOf(days, box), moved), locale), y = box.y + box.height / 2
  const until = glide(days => placeOfToday(days, box)), progress = now.enter(1)
  context.fillStyle = soft + '50'
  context.fillRect(box.x, y - 3, box.width * progress, 6)
  glowing(context, accent, 24, faint => {
    context.fillStyle = faint(accent)
    context.fillRect(box.x, y - 4, (until - box.x) * progress, 8)
  })
  places.forEach((place, i) => {
    const arrival = now.arrival(i), { colour, openness } = looks[i]
    if (!arrival) return
    apart(context, () => {
      context.globalAlpha = arrival * now.light(i) * place.opacity
      context.fillStyle = soft + '70'
      context.fillRect(place.point - 1.5, place.isAbove ? y - stem * arrival : y, 3, stem * arrival)
      point(context, [place.point, y], radius * arrival, colour, openness)
      let top = place.y
      for (const [block, tone] of [[place.date, legible(colour)], [place.name, ink], [place.note, soft]]) {
        if (!block) continue
        rise(context, block, { x: place.x, y: top, colour: tone, progress: arrival, align: 'center' })
        top += heightOf(block)
      }
    })
  })
  if (today) rise(context, { lines: [wordForToday(locale)], size: 28, weight: 700 }, { x: Math.min(box.x + box.width - 40, Math.max(box.x + 40, until)), y: y + 16, colour: legible(accent), progress: now.enter(4), align: 'center', halo: ground })
}
