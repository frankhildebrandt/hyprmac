/** Rows of signs that say what works, what works in part, what does not and what nobody has checked yet. */
import { MathUtils } from 'three'
import { seal } from './rating.mjs'
import { apart, glowing, ink, legible, ratings, soft } from './style.mjs'
import { alike, heightOf, rise } from './text.mjs'

const { clamp } = MathUtils
/** Without any of these a cell has nothing to say. */
const kinds = ['yes', 'partial', 'no', 'open']
const highest = 140, widest = 300, gap = 40, least = 20

/** For every cell and every kind of sign how much of it is visible. */
export const values = ({ matrix: { rows } }) => rows.flatMap(({ cells }) => cells.flatMap(cell => kinds.map(kind => Number(kind === cell))))
/** The signs are right from the beginning, only the rows appear one after the other. */
export const origins = values

function layout(context, { matrix: { columns, rows } }, box) {
  const wide = Math.min(widest, box.width * (columns.length > 4 ? .68 : .6) / columns.length), left = box.x + box.width - wide * columns.length
  const heads = alike(context, columns.map(text => ({ text, limits: { width: wide * .92, lines: 2, size: 38, least, weight: 600 } })))
  const head = Math.max(...heads.map(heightOf)) + 18, height = Math.min(highest, (box.height - head) / rows.length)
  const size = Math.max(least, Math.min(52, height * (height > 90 ? .4 : .56)))
  const names = alike(context, rows.map(({ text }) => ({ text, limits: { width: left - box.x - gap, lines: height > 90 ? 2 : 1, size, least: Math.max(least, size * .6), weight: 500 } })))
  return { heads, names, left, wide, height, top: box.y + head }
}

export function areas(context, card, box) {
  const { top, height } = layout(context, card, box)
  return card.matrix.rows.map((_, i) => ({ x: box.x - 24, y: top + i * height + 2, width: box.width + 48, height: height - 4 }))
}

function ring(context, [x, y], radius, colour, line, progress) {
  Object.assign(context, { strokeStyle: colour, lineWidth: line })
  context.beginPath()
  context.arc(x, y, (radius - line / 2) * progress, 0, 7)
  context.stroke()
}

/** Half of a disc, so that it does not only differ by its colour. */
function half(context, place, radius, progress) {
  const colour = ratings.warning
  glowing(context, colour, 18, faint => {
    ring(context, place, radius, faint(colour), radius * .16, progress)
    context.fillStyle = faint(colour)
    context.beginPath()
    context.arc(...place, radius * progress, Math.PI / 2, Math.PI * 1.5)
    context.fill()
  })
}

const signs = {
  yes: (context, ...place) => seal(context, 'good', ...place),
  partial: half,
  no: (context, ...place) => seal(context, 'bad', ...place),
  open: (context, place, radius, progress) => ring(context, place, radius * .92, soft, radius * .16, progress),
}

/** The old sign leaves before the new one comes. */
function cell(context, place, radius, shares) {
  kinds.forEach((kind, k) => {
    const progress = clamp(2 * shares[k] - 1, 0, 1)
    if (progress) signs[kind](context, place, radius, progress)
  })
  const nothing = clamp(1 - 2 * shares.reduce((sum, share) => sum + share, 0), 0, 1)
  if (!nothing) return
  apart(context, () => {
    context.globalAlpha *= nothing * .5
    context.fillStyle = soft
    context.fillRect(place[0] - radius * .4, place[1] - 2, radius * .8, 4)
  })
}

export function paint(context, card, box, now) {
  const { columns, rows } = card.matrix, { heads, names, left, wide, height, top } = layout(context, card, box), radius = Math.min(40, height * .36)
  heads.forEach((block, k) => rise(context, block, { x: left + (k + .5) * wide, y: top - 18 - heightOf(block), colour: legible(card.accent), progress: now.enter(2), align: 'center' }))
  rows.forEach((_, i) => {
    const arrival = now.arrival(i), y = top + i * height, middle = y + height / 2
    if (!arrival) return
    apart(context, () => {
      context.globalAlpha = arrival * now.light(i)
      if (i % 2 === 0) apart(context, () => {
        context.fillStyle = soft + '14'
        context.beginPath()
        context.roundRect(box.x - 20, y, box.width + 40, height, Math.min(16, height * .2))
        context.fill()
      })
      rise(context, names[i], { x: box.x, y: middle - heightOf(names[i]) / 2, colour: ink, progress: arrival })
      columns.forEach((_, k) => {
        const first = (i * columns.length + k) * kinds.length
        cell(context, [left + (k + .5) * wide, middle], radius * arrival, kinds.map((_, n) => now.value(first + n)))
      })
    })
  })
}
