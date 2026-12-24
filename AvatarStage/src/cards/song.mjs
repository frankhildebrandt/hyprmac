/** The loudness of a song as a wave, with its sections, their times and a marked place. */
import { apart, glowing, ink, legible, ratings, soft } from './style.mjs'
import { alike, fit, heightOf, rise, widthOf } from './text.mjs'
import { clock } from './timer.mjs'

const highest = 640, foot = 104, space = 14, timeSize = 28, headSize = 44
const names = { size: 46, least: 20, weight: 600 }
/** From this size on, all names stay in one row. */
const readable = 26

/** The marked second, and how much there is one. */
export const values = ({ song: { at } }) => [at ?? 0, Number(at !== undefined)]
export const origins = values

const time = (seconds, size = timeSize, weight = 500) => ({ lines: [clock(Math.floor(seconds))], size, weight })

function layout({ song: { sections }, image }, box) {
  const height = Math.min(highest, box.height), x = seconds => box.x + box.width * seconds / image.seconds
  return { x, top: box.y + .4 * (box.height - height), height, ends: sections.map((_, i) => x(sections[i + 1]?.from ?? image.seconds)) }
}

export function areas(context, card, box) {
  const { x, top, height, ends } = layout(card, box)
  return card.song.sections.map(({ from }, i) => ({ x: x(from), y: top, width: ends[i] - x(from), height }))
}

/** A name ends where the next one in its row begins. Short sections share two rows by turns. */
function titles(context, sections, { x, ends }) {
  const inRows = rows => alike(context, sections.map(({ text, from }, i) => ({
    text, limits: { ...names, width: Math.max(names.least, (ends[i + rows - 1] ?? ends.at(-1)) - x(from) - space) },
  })))
  const alone = inRows(1), rows = alone.every(({ size, isCut }) => size >= readable && !isCut) ? 1 : 2
  const blocks = rows === 1 ? alone : inRows(2), line = Math.max(...blocks.map(heightOf))
  return { height: rows * line + space, line, blocks, top: i => (rows - 1 - i % rows) * line }
}

/** All parts of the wave in one colour. What has not been played yet is weaker as soon as a place is marked. */
function wave(context, levels, { x, middle, room, pitch, colour, alpha, progress }) {
  glowing(context, colour, 10, faint => {
    context.fillStyle = faint(colour, alpha)
    context.beginPath()
    for (const [i, level] of levels) {
      const height = Math.max(4, level * room * progress)
      context.rect(x + i * pitch, middle - height / 2, pitch * .66, height)
    }
    context.fill()
  })
}

/** The times of the sections, as long as they do not touch each other or the end of the song. */
function times(context, sections, { x, y, seconds, right }, now) {
  const end = time(seconds)
  rise(context, end, { x: right, y, colour: soft, progress: now.enter(3), align: 'right' })
  let free = 0
  const last = right - widthOf(context, end) - space
  sections.forEach(({ from }, i) => {
    const block = time(from), width = widthOf(context, block)
    if (x(from) < free || x(from) + width > last) return
    free = x(from) + width + space
    rise(context, block, { x: x(from), y, colour: soft, progress: now.arrival(i), opacity: now.light(i) })
  })
}

function playhead(context, seconds, { x, y, height, left, right }, progress) {
  const block = time(seconds, headSize, 700), half = widthOf(context, block) / 2
  apart(context, () => {
    context.globalAlpha *= progress
    context.fillStyle = ink
    context.fillRect(x - 2.5, y, 5, height)
  })
  rise(context, block, { x: Math.min(right - half, Math.max(left + half, x)), y: y + height + 2, colour: ink, progress, align: 'center' })
}

export function paint(context, card, box, now) {
  const { song: { sections }, image: { levels, seconds } } = card, places = layout(card, box), { x, top, height } = places
  const heads = titles(context, sections, places), start = top + heads.height, room = height - heads.height - foot, bottom = start + room
  const marked = now.value(1), at = now.value(0), pitch = box.width / levels.length
  const sectionOf = i => sections.findLastIndex(({ from }) => from <= (i + .5) / levels.length * seconds)
  const parts = levels.map((level, i) => ({ i, level, section: sectionOf(i), isLater: i / levels.length * seconds > at }))
  const pieces = [-1, ...sections.keys()].flatMap(section => [false, true].map(isLater => ({ section, isLater })))
  for (const { section, isLater } of pieces) {
    const own = parts.filter(part => part.section === section && part.isLater === isLater), progress = section < 0 ? now.enter(2) : now.arrival(section)
    if (!own.length || !progress) continue
    wave(context, own.map(({ i, level }) => [i, level]), {
      x: box.x, middle: start + room / 2, room, pitch, progress, colour: ratings[sections[section]?.rating] ?? card.accent,
      alpha: progress * (section < 0 ? .5 : now.light(section)) * (isLater ? 1 - .6 * marked : 1),
    })
  }
  sections.forEach(({ from, rating }, i) => {
    const progress = now.arrival(i), colour = ratings[rating] ?? card.accent
    apart(context, () => {
      context.globalAlpha = progress * now.light(i)
      context.fillStyle = colour
      const name = top + heads.top(i), isAbove = heads.top(i) === 0 && heads.height > heads.line + space
      context.fillRect(x(from), name, 3, isAbove ? heads.line : bottom - name)
      if (isAbove) context.fillRect(x(from), start - space, 3, bottom - start + space)
      rise(context, heads.blocks[i], { x: x(from) + space - 4, y: top + heads.top(i), colour: rating ? legible(colour) : ink, progress })
    })
  })
  times(context, sections, { x, y: bottom + 6, seconds, right: box.x + box.width }, now)
  if (marked) playhead(context, at, { x: x(at), y: start - 6, height: room + 48, left: box.x, right: box.x + box.width }, marked)
}
