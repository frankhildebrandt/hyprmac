/** Who calls whom in which order. Every message is a numbered arrow between the lines of two actors. */
import { arrow } from './pointer.mjs'
import { apart, blend, glowing, ground, ink, legible, over, ratings, soft } from './style.mjs'
import { alike, fit, heightOf, rise, widthOf } from './text.mjs'

const gap = 24, highest = 104, loop = 54, least = 20
const alongLine = .8

function layout(context, { sequence: { actors, messages } }, box) {
  const slot = box.width / actors.length
  const names = alike(context, actors.map(text => ({ text, limits: { width: slot - gap - 28, lines: 2, size: 40, least, weight: 600 } })))
  const head = Math.max(...names.map(heightOf)) + 32, top = box.y + head + 14
  const pitch = Math.min(highest, (box.y + box.height - top) / messages.length)
  return { names, head, top, pitch, slot, x: name => box.x + (actors.indexOf(name) + .5) * slot }
}

export function areas(context, card, box) {
  const { top, pitch, x } = layout(context, card, box)
  return card.sequence.messages.map(({ from, to }, i) => {
    const left = Math.min(x(from), x(to)), right = Math.max(x(from), x(to), left + loop)
    return { x: left, y: top + i * pitch, width: right - left, height: pitch }
  })
}

function actor(context, name, middle, { slot, head, bottom }, { y }, colour, progress) {
  apart(context, () => {
    context.globalAlpha = progress
    context.fillStyle = blend([[colour, .22], [ground, .78]])
    context.beginPath()
    context.roundRect(middle - (slot - gap) / 2, y, slot - gap, head, 18)
    context.fill()
    Object.assign(context, { strokeStyle: soft + '60', lineWidth: 3 })
    context.setLineDash([3, 11])
    context.beginPath()
    context.moveTo(middle, y + head)
    context.lineTo(middle, y + head + (bottom - y - head) * progress)
    context.stroke()
  })
  rise(context, name, { x: middle, y: y + (head - heightOf(name)) / 2, colour: ink, progress, align: 'center' })
}

/** The arrow grows from its number to the other actor. A step of its own turns back to the same line. */
function line(context, { start, end, y, back, isReply, colour }, progress) {
  const way = Math.sign(end - start) || -1, tip = end - way * 9
  Object.assign(context, { strokeStyle: colour, fillStyle: colour, lineWidth: 4, lineJoin: 'round' })
  apart(context, () => {
    if (isReply) context.setLineDash([14, 11])
    context.beginPath()
    context.moveTo(start, back ? y - back : y)
    if (back) for (const place of [[start + loop, y - back], [start + loop, y], [start + 14, y]]) context.lineTo(...place)
    else context.lineTo(start + (tip - way * 10 - start) * progress, y)
    context.stroke()
  })
  arrow(context, { point: [back ? start + 9 : start + (tip - start) * progress, y], angle: way < 0 ? Math.PI : 0 }, 17)
}

function number(context, text, x, y, radius, colour) {
  glowing(context, colour, 14, faint => {
    context.fillStyle = faint(colour)
    context.beginPath()
    context.arc(x, y, radius, 0, 7)
    context.fill()
  })
  const block = { lines: [text], size: Math.max(18, radius * 1.15), weight: 700 }
  rise(context, block, { x, y: y - block.size * .57, colour: over(colour), progress: 1, align: 'center' })
}

/** Words keep their size if there is room for them, then they get smaller or take a second line. */
function wording(context, text, width, pitch) {
  const size = Math.max(least, Math.min(38, pitch * .4)), block = fit(context, text, { width, size, least, weight: 600 })
  return block.isCut && pitch * .25 >= least ? fit(context, text, { width, lines: 2, size: pitch * .25, least, weight: 600 }) : block
}

/** The words of a step of its own stand beside it. Those of an arrow stand above it, or begin at its number if they are longer. They turn to the other side if they have more room there. */
function placed(context, text, { start, end, y, back, radius }, box, pitch) {
  const clear = radius + 10, inner = Math.abs(end - start) - 2 * clear, whole = wording(context, text, box.width, pitch), wide = widthOf(context, whole)
  const topOf = words => back ? y - back / 2 - heightOf(words) / 2 : y - radius * .8 - heightOf(words)
  if (!back && wide <= inner) return { words: whole, x: (start + end) / 2, y: topOf(whole), align: 'center' }
  const after = start + (back ? loop + 14 : clear), before = start - clear
  const right = { x: after, align: 'left', room: box.x + box.width - after }, left = { x: before, align: 'right', room: before - box.x }
  const [first, second] = end < start ? [left, right] : [right, left]
  const { room, ...side } = first.room >= Math.min(wide, second.room) ? first : second, words = wording(context, text, room, pitch)
  return { ...side, words, y: topOf(words) }
}

export function paint(context, card, box, now) {
  const { actors, messages } = card.sequence, places = layout(context, card, box), { names, top, pitch, x } = places
  const bottom = top + pitch * messages.length, radius = Math.min(21, Math.max(11, pitch * .3))
  actors.forEach((name, i) => actor(context, names[i], x(name), { ...places, bottom }, box, card.accent, now.enter(2 + i * .4)))
  messages.forEach(({ from, to, text, reply, rating }, i) => {
    const progress = now.arrival(i), colour = ratings[rating] ?? card.accent
    if (!progress) return
    const way = { start: x(from), end: x(to), y: top + (i + alongLine) * pitch, back: from === to ? pitch * .42 : 0, isReply: reply, radius }
    const { words, ...place } = placed(context, text, way, box, pitch)
    apart(context, () => {
      context.globalAlpha = now.light(i) * Math.min(1, progress * 3)
      line(context, { ...way, colour }, progress)
      number(context, String(i + 1), way.start, way.y - way.back, radius, colour)
      rise(context, words, { ...place, colour: rating ? legible(colour) : ink, progress, halo: ground })
    })
  })
}
