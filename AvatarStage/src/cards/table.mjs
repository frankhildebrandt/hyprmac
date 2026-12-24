/** Rows of short texts. The columns share the width by their longest text, numbers align to the right. */
import { apart, font, ink, legible, soft } from './style.mjs'
import { leading, rise } from './text.mjs'

const gap = 70, largest = 72, least = 26

/** A number with a sign before it and a short unit after it. */
export const isNumeric = text => /^[^\p{L}\d]*\d[\d.,’' ]*(?:[^\d]{0,8})$/u.test(text)

const weightOf = column => column ? 400 : 600

function columnsOf(context, { columns, rows }, size) {
  return rows[0].map((_, i) => {
    const filled = rows.map(row => row[i]).filter(Boolean)
    const measure = (text, weight) => {
      context.font = font(size, weight)
      return context.measureText(text).width
    }
    return {
      isRight: i > 0 && filled.length > 0 && filled.every(isNumeric),
      natural: Math.max(size, measure(columns?.[i] ?? '', 600), ...filled.map(text => measure(text, weightOf(i)))),
    }
  })
}

/** The largest type at which all columns stand side by side. Spare room goes between them. */
function layout(context, { table }, box) {
  const lines = table.rows.length + (table.columns ? 1 : 0), height = Math.min(176, box.height / lines)
  let size = Math.min(largest, height * .5), columns = columnsOf(context, table, size)
  const total = () => columns.reduce((sum, column) => sum + column.natural, 0) + gap * (columns.length - 1)
  while (total() > box.width && size * .95 > least) columns = columnsOf(context, table, size *= .95)
  const spare = (box.width - total()) / Math.max(1, columns.length - 1), squeeze = Math.min(1, box.width / total())
  let left = box.x
  const places = columns.map(({ natural, isRight }) => {
    const width = natural * squeeze, x = isRight ? left + width : left
    left += width + gap * squeeze + Math.max(0, spare)
    return { x, width, align: isRight ? 'right' : 'left' }
  })
  return { size, height, places, top: box.y + (table.columns ? height : 0) }
}

export const areas = (context, card, box) => {
  const { height, top } = layout(context, card, box)
  return card.table.rows.map((_, i) =>
    ({ x: box.x - 24, y: top + i * height + 3, width: box.width + 48, height: height - 6 }))
}

function line(context, box, y, colour, share) {
  context.fillStyle = colour
  context.fillRect(box.x, y - 1.5, box.width * share, 3)
}

export function paint(context, card, box, now) {
  const { columns, rows } = card.table, { size, height, places, top } = layout(context, card, box)
  const row = (cells, y, look) => cells.forEach((text, i) => {
    const { x, width, align } = places[i]
    const block = { lines: [text], size, weight: look.weight ?? weightOf(i) }
    context.font = font(size, block.weight)
    const squeeze = Math.min(1, width / Math.max(1, context.measureText(text).width))
    if (text) rise(context, { ...block, size: size * squeeze }, { x, y: y + (height - size * leading) / 2, align, ...look })
  })
  if (columns) {
    row(columns, box.y, { weight: 600, colour: legible(card.accent), progress: now.enter(2) })
    line(context, box, top, card.accent, now.enter(2))
  }
  rows.forEach((cells, i) => {
    const arrival = now.arrival(i), y = top + i * height
    if (!arrival) return
    apart(context, () => {
      context.globalAlpha = now.light(i)
      row(cells, y, { colour: ink, progress: arrival })
      if (i < rows.length - 1) line(context, box, y + height, soft + '40', arrival)
    })
  })
}
