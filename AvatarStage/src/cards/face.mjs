/** Lay out a card and paint it at one moment. The same card and moment always give the same picture. */
import * as side from './aside.mjs'
import * as bars from './bars.mjs'
import * as board from './board.mjs'
import * as changes from './changes.mjs'
import * as code from './code.mjs'
import * as columns from './columns.mjs'
import * as decisions from './decisions.mjs'
import * as flow from './flow.mjs'
import * as funnel from './funnel.mjs'
import * as gallery from './gallery.mjs'
import * as heatmap from './heatmap.mjs'
import * as items from './items.mjs'
import * as line from './line.mjs'
import * as matrix from './matrix.mjs'
import * as number from './number.mjs'
import * as quote from './quote.mjs'
import * as ring from './ring.mjs'
import * as scatter from './scatter.mjs'
import * as sequence from './sequence.mjs'
import * as series from './series.mjs'
import * as song from './song.mjs'
import * as steps from './steps.mjs'
import { signature } from './signature.mjs'
import { accent, background as grounds, blend, font, ground, height, ink, legible, margin, soft, width } from './style.mjs'
import * as table from './table.mjs'
import { fit, heightOf, rise } from './text.mjs'
import * as tiles from './tiles.mjs'
import * as timeline from './timeline.mjs'
import * as timer from './timer.mjs'
import * as waterfall from './waterfall.mjs'

const charts = { bars, line, ring, waterfall, heatmap, funnel, scatter }, contents = { items, number, tiles, steps, columns, table, flow, sequence, timeline, code, timer, decisions, board, matrix, changes, song, pictures: gallery }
/** These charts use the series in their own way. */
const special = ['heatmap', 'scatter']
const bodyOf = card => (card.chart?.series && !special.includes(card.chart.kind) ? series : charts[card.chart?.kind]) ?? contents[Object.keys(contents).find(name => card[name])]

const spacing = 5

/** One line in widely spaced capitals. */
function heading(context, text, room) {
  const capitals = text.toUpperCase()
  return fit(context, capitals, { width: room - spacing * capitals.length, size: 40, least: 24, weight: 700 })
}

/** The largest type of the title and of the words around the content. A crowded card needs its room for the content. */
const usual = { title: 98, words: 54, least: 38 }, crowded = { title: 64, words: 36, least: 30 }, dense = { title: 46, words: 26, least: 22 }
/** The lowest line of the content that can be read well. */
const lowest = 80
/** Below this height even small type touches the next line. */
const tightest = 44
/** A scatter needs about the height of this many lines, a funnel one line for every step. */
const scatterLines = 5.5
/** A decision has a question and a note, a change two bars. */
const decisionLines = 1.6, changeLines = 1.5
/** The arrows of a sequence stand close together below the names. */
const messageLines = .7
/** The fullest lane of a board with its title. */
const laneLines = ({ lanes, entries }) => 1 + .7 * Math.max(...lanes.map(name => entries.filter(({ lane }) => lane === name).length))
const linesOf = ({ items, steps, table, columns, chart, board, decisions, changes, sequence, matrix }) => chart?.kind === 'scatter' ? scatterLines
  : decisions ? decisions.length * decisionLines
  : changes ? changes.length * changeLines
  : board ? laneLines(board)
  : sequence ? 1 + sequence.messages.length * messageLines
  : (items ?? steps ?? table?.rows ?? matrix?.rows ?? (chart?.kind === 'funnel' ? chart.values : undefined))?.length ?? Math.max(0, ...(columns ?? []).map(column => column.items.length + 1))

/** The longest text that still counts as the line below the title of an opening slide. */
const subtitle = 120
const isOpening = card => !bodyOf(card) && !(card.text?.length > subtitle)

/** A title usually has two lines, a very long one takes a third. On an opening slide it is the largest. */
function headline(context, card, room, largest) {
  const { title, text, image } = card, isTitle = isOpening(card)
  const limits = { width: room, lines: isTitle || image ? 3 : 2, size: isTitle ? text ? 140 : 170 : largest, least: isTitle ? 90 : Math.min(60, largest * .8), weight: 700 }
  const block = fit(context, title, limits)
  return block.isCut ? fit(context, title, { ...limits, lines: 3, least: isTitle ? 60 : 44 }) : block
}

/** The places of the heading, the introduction, the caption and the content between them. */
function layout(context, card, type = usual) {
  const body = bodyOf(card), inner = side.roomBeside(card), label = card.label && heading(context, card.label, inner)
  const title = card.title && headline(context, card, inner, type.title)
  const lead = card.lead && fit(context, card.lead, { width: inner, lines: 2, size: type.words, least: type.least, weight: 400 })
  const below = (label ? 78 : 0) + (title ? heightOf(title) : 0), leadTop = below && lead ? below + 14 : below
  const above = leadTop + (lead ? heightOf(lead) : 0)
  const { words, author: name } = card.text && !body && !title ? quote.credited(card.text) : { words: card.text }
  const text = words && fit(context, words, body
    ? { width: inner, lines: 2, size: type.words, least: type.least, weight: 400 }
    : { width: inner, lines: title ? 7 : 5, size: title ? 78 : 130, least: 40, weight: title ? 400 : 600 })
  const caption = text ? heightOf(text) : 0
  const author = name && quote.authorOf(context, name, { width: inner, size: text.size }), mark = author && !above && text.lines.length < 4 ? quote.markHeight : 0
  const content = body ? 0 : above + mark + caption + (text && above ? 46 : 0) + quote.roomFor(author)
  const top = body ? margin - 20 : (height - content) / 2
  const start = top + above + (above ? card.chart ? 74 : 52 : 0)
  const box = { x: margin, y: start, width: inner, height: height - margin + 30 - start - (caption ? caption + 40 : 0) }
  if (type === usual && box.height < lowest * linesOf(card)) return layout(context, card, crowded)
  if (type === crowded && box.height < tightest * linesOf(card)) return layout(context, card, dense)
  const captionTop = body ? height - margin + 30 - caption : top + content - quote.roomFor(author) - caption
  return { body, label, title, lead, text, author, mark, top, box, leadTop: top + leadTop, captionTop, authorTop: top + content - (author ? heightOf(author) : 0) }
}

/** The numbers of a card that glide to new ones. */
export const values = card => bodyOf(card)?.values?.(card) ?? []

/** The numbers from which the first ones glide, if they do not begin at 0. */
export const origins = card => bodyOf(card)?.origins?.(card)

/** Pictures per second of a card on which something never comes to rest. */
export const pace = card => bodyOf(card)?.pace?.(card)

/** The middle and size of every entry as shares of the card. */
export function entries(context, card) {
  const { body, box } = layout(context, card)
  return (body?.areas(context, card, box) ?? []).map(area => ({
    x: (area.x + area.width / 2) / width, y: (area.y + area.height / 2) / height,
    width: area.width / width, height: area.height / height,
  }))
}

const night = ['#0d2436', '#060f18']

/** What lies behind everything. Only the usual night has a shine. */
export function background(context, colour = accent) {
  const depth = context.createLinearGradient(0, 0, width * .4, height), colours = grounds ?? night
  colours.forEach((colour, i) => depth.addColorStop(i / Math.max(1, colours.length - 1), colour))
  context.fillStyle = depth
  context.fillRect(0, 0, width, height)
  if (grounds) return
  const shine = context.createRadialGradient(width * .92, 0, 0, width * .92, 0, width * .62)
  shine.addColorStop(0, colour + '3d')
  shine.addColorStop(1, colour + '00')
  context.fillStyle = shine
  context.fillRect(0, 0, width, height)
}

/** The glass dims a block like a night. In a design it fades into the background instead. */
const settled = ({ colour, light, ...block }) => ({ ...block, colour: blend([[colour, light], [ground, 1 - light]]), light: 1 })

/** The answer are the parts that stand out of the display as blocks. */
export function face(context, plain, now, locale) {
  const card = grounds ? { ...plain, accent } : { accent, ...plain }
  const { body, label, title, lead, text, author, mark, top, box, leadTop, captionTop, authorTop } = layout(context, card)
  context.globalAlpha = 1
  background(context, card.accent)
  side.paint(context, card, now)
  signature(context, { isOpening: isOpening(card), top, isFull: side.aside(card)?.isFull })
  if (label) {
    context.letterSpacing = spacing + 'px'
    rise(context, label, { x: margin, y: top, colour: legible(card.accent), progress: now.enter(0) })
    context.letterSpacing = '0px'
  }
  if (title) rise(context, title, { x: margin, y: top + (label ? 78 : 0), colour: ink, progress: now.enter(1) })
  if (lead) rise(context, lead, { x: margin, y: leadTop, colour: soft, progress: now.enter(2) })
  const blocks = body?.paint(context, card, box, now, locale) ?? []
  if (mark) quote.paintMark(context, { x: margin, y: top, colour: card.accent, progress: now.enter(1) })
  if (author) rise(context, author, { x: margin, y: authorTop, colour: soft, progress: now.enter(5) })
  if (text) rise(context, text, { x: margin, y: captionTop, colour: title || body ? soft : ink, progress: body ? now.caption : now.enter(2) })
  context.font = font(40)
  return grounds ? blocks.map(settled) : blocks
}
