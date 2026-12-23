/** A plan: names at the left, a bar for every period and a diamond for a single date. */
import { MathUtils } from 'three'
import { turning } from './axis.mjs'
import { today as wordForToday, ticks } from './dates.mjs'
import { apart, blend, faded, font, glowing, ground, ink, legible, soft } from './style.mjs'
import { alike, fit, heightOf, rise, widthOf } from './text.mjs'

const { lerp, smoothstep } = MathUtils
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

/** The dates of a scale. gap is the least number of days between two of them. */
function datesOf([low, high], width, locale) {
  const list = ticks(low, high, Math.max(2, Math.floor(width / 170)), locale), gap = Math.min(...list.slice(1).map(({ day }, i) => day - list[i].day))
  return list.map(date => ({ ...date, gap, opacity: 1 }))
}

/** Dates that both scales have stay. The others leave before the new ones come. */
function renewed(from, to, share) {
  if (!from) return to
  const twin = (list, { day, text }) => list.find(date => date.day === day && date.text === text)
  return [
    ...from.filter(date => !twin(to, date)).map(date => ({ ...date, opacity: date.opacity * Math.max(0, 1 - 2 * share) })),
    ...to.map(date => {
      const last = twin(from, date)
      return last ? { ...date, gap: Math.max(last.gap, date.gap), opacity: lerp(last.opacity, 1, share) } : { ...date, opacity: Math.max(0, 2 * share - 1) }
    }),
  ]
}

/** On the way to another scale, dates are out of sight as long as they have too little room or lie outside. */
function scale(context, { top, left, width, bottom }, dates, placeOf, progress) {
  context.font = font(tickSize, 500)
  for (const { day, text, gap, opacity } of dates) {
    const x = placeOf(day), wide = context.measureText(text).width, outside = Math.max(0, left - x, x - left - width)
    const shown = opacity * smoothstep(placeOf(day + gap) - x, wide * .85, wide * 1.1) * (1 - smoothstep(outside, 1, 90))
    if (!shown) continue
    context.fillStyle = faded(soft, .22 * shown)
    context.fillRect(x - 1, top, 2, (bottom - top) * progress)
    rise(context, { lines: [text], size: tickSize, weight: 500 }, { x: Math.min(left + width - wide / 2, x), y: bottom + 18, colour: soft, progress, align: 'center', opacity: shown })
  }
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
  rise(context, { lines: [wordForToday(locale)], size: 30, weight: 700 }, { x, y: top - 52, colour: legible(accent), progress, align: 'center' })
}

/** A note stands after its bar, before it, or inside of it if there is no room beside it. That does not depend on a bar that still grows. */
function sideOf({ to, from, span: [low, high] }, i, isBar, { width }, room) {
  const [start, end] = [from[i], isBar ? to[i] : from[i]].map(day => (day - low) / (high - low) * width)
  if (end + room <= width) return 'after'
  return start < room && end - start >= room + 20 ? 'inside' : 'before'
}

export function paint(context, card, box, now, { days: { from, to, today, span: [low, high] }, glide, looks, locale }) {
  const drawn = layout(context, card, box), { top, height, names, left, width } = drawn
  const placeOf = day => left + (day - low) / (high - low) * width
  scale(context, drawn, glide(days => datesOf(days.span, width, locale), renewed), placeOf, now.enter(2))
  card.timeline.entries.forEach(({ to: isBar, note }, i) => {
    const arrival = now.arrival(i), middle = top + (i + .5) * height, { colour, openness } = looks[i]
    if (!arrival) return
    apart(context, () => {
      context.globalAlpha = Math.min(1, arrival * 2) * now.light(i)
      rise(context, names[i], { x: box.x, y: middle - heightOf(names[i]) / 2, colour: ink, progress: arrival })
      const x = placeOf(from[i]), thick = Math.min(54, height * .56), wide = isBar ? Math.max(12, (placeOf(to[i]) - x) * arrival) : thick * .55
      if (isBar) bar(context, { x, width: wide, y: middle - thick / 2, height: thick, colour, openness })
      else diamond(context, x, middle, thick * .55 * arrival, colour)
      if (!note) return
      const words = fit(context, note, { width: width * .4, size: Math.min(32, height * .4), least: 18, weight: 500 }), room = widthOf(context, words)
      const tip = isBar ? 0 : wide, { side, opacity } = glide(days => sideOf(days, i, isBar, drawn, tip + 20 + room), turning)
      const place = {
        after: { x: Math.min(x + wide + 20, left + width - room), align: 'left', colour: soft, halo: ground },
        before: { x: Math.max(left + room, x - 20 - tip), align: 'right', colour: soft, halo: ground },
        inside: { x: x + 20, align: 'left', colour: blend([[ground, 1 - openness], [ink, openness]]) },
      }[side]
      rise(context, words, { ...place, y: middle - heightOf(words) / 2, progress: arrival, opacity })
    })
  })
  if (today) marker(context, placeOf(today), drawn, card.accent, now.enter(4), locale)
}
