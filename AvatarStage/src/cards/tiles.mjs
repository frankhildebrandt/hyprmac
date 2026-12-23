/** A dashboard. Every tile holds one value with its change and a small line of earlier values. */
import { MathUtils } from 'three'
import { counting, decimals, format } from './number.mjs'
import { ratings } from './rating.mjs'
import { apart, glowing, ink, soft } from './style.mjs'
import { alike, fit, rise } from './text.mjs'

const { clamp } = MathUtils
const gap = 34, points = 24, padding = 44

/** The latest points of a history lie on the same places, so a longer one moves on by one point. */
const stretched = ({ history, value }) =>
  Array.from({ length: points }, (_, i) => history?.[Math.max(0, history.length - points + i)] ?? value)

export const values = ({ tiles }) => [...tiles.map(tile => tile.value), ...tiles.flatMap(stretched)]

/** As many tiles side by side as stay readable. A few of them stand near the middle of the box. */
export const areas = (context, { tiles }, box) => {
  const most = box.width < 1100 ? 2 : 3, across = tiles.length === 4 ? 2 : Math.min(most, tiles.length)
  const down = Math.ceil(tiles.length / across)
  const width = (box.width - gap * (across - 1)) / across, height = Math.min(460, (box.height - gap * (down - 1)) / down)
  const top = box.y + .4 * (box.height - down * height - (down - 1) * gap)
  return tiles.map((_, i) =>
    ({ x: box.x + (i % across) * (width + gap), y: top + Math.floor(i / across) * (height + gap), width, height }))
}

function pane(context, { x, y, width, height }, colour) {
  const depth = context.createLinearGradient(0, y, 0, y + height)
  depth.addColorStop(0, colour + '24')
  depth.addColorStop(1, colour + '0a')
  Object.assign(context, { fillStyle: depth, strokeStyle: colour + '50', lineWidth: 2.5 })
  context.beginPath()
  context.roundRect(x, y, width, height, 24)
  context.fill()
  context.stroke()
}

/** An arrow up or down, followed by the amount. right is the end of the line. Returns its width. */
function trendLine(context, trend, { right, y, width, size, colour, progress, locale }) {
  const amount = fit(context, format(Math.abs(trend), decimals([trend]), locale), { width: width - size, size, weight: 600 })
  const wide = context.measureText(amount.lines[0]).width
  rise(context, amount, { x: right, y, colour, progress, align: 'right' })
  if (!trend) return wide
  const way = Math.sign(trend), middle = y + size * .6, x = right - wide - size * .62, half = size * .3
  context.fillStyle = colour
  context.beginPath()
  context.moveTo(x, middle - way * half)
  context.lineTo(x + half, middle + way * half)
  context.lineTo(x - half, middle + way * half)
  context.fill()
  return wide + size
}

/** The line fills the lower part of the tile and fades towards its edge. */
function spark(context, places, bottom, colour, progress) {
  const trace = () => {
    context.beginPath()
    places.forEach(([x, y], i) => context[i ? 'lineTo' : 'moveTo'](x, y))
  }
  const [left] = places[0], [right, end] = places.at(-1)
  apart(context, () => {
    context.beginPath()
    context.rect(left - 10, 0, (right - left + 20) * progress, bottom)
    context.clip()
    trace()
    context.lineTo(right, bottom)
    context.lineTo(left, bottom)
    const haze = context.createLinearGradient(0, Math.min(...places.map(([, y]) => y)), 0, bottom)
    haze.addColorStop(0, colour + '40')
    haze.addColorStop(1, colour + '00')
    context.fillStyle = haze
    context.fill()
    glowing(context, colour, 18, faint => {
      trace()
      Object.assign(context, { strokeStyle: faint(colour), lineWidth: 6, lineJoin: 'round', lineCap: 'round' })
      context.stroke()
      context.fillStyle = faint(ink)
      context.beginPath()
      context.arc(right, end, 8, 0, 7)
      context.fill()
    })
  })
}

/** The value that a tile reaches, and the room that its unit leaves. */
function goalOf({ value, unit }, width, size, locale) {
  const text = format(value, decimals([value], unit), locale)
  return { text, limits: { width: width * (unit ? .72 : 1), size, least: 30, weight: 700 } }
}

export function paint(context, card, box, now, locale) {
  const places = areas(context, card, box), hasHistory = card.tiles.some(tile => tile.history)
  const { width, height } = places[0], inner = width - 2 * padding, labelSize = Math.min(44, height * .15)
  const usual = Math.min(150, height * (hasHistory ? .34 : .44)), goals = card.tiles.map(tile => goalOf(tile, inner, usual, locale))
  const sizes = alike(context, goals).map(({ size }) => size), largest = Math.max(...sizes)
  card.tiles.forEach((tile, i) => {
    const arrival = now.arrival(i), area = places[i], colour = ratings[tile.rating] ?? card.accent
    if (!arrival) return
    apart(context, () => {
      context.globalAlpha = arrival * now.light(i)
      context.translate(0, (1 - arrival) * 60)
      pane(context, area, colour)
      const { x, y } = area, top = y + height * (hasHistory ? .3 : .36)
      const taken = tile.trend === undefined ? 0 : 20 + trendLine(context, tile.trend, {
        right: x + width - padding, y: y + padding * .7, width: inner * .5, size: labelSize, colour: tile.rating ? colour : soft, progress: arrival, locale,
      })
      const label = fit(context, tile.label, { width: inner - taken, size: labelSize, weight: 600 })
      rise(context, label, { x: x + padding, y: y + padding * .7, colour: soft, progress: arrival })
      const { text: goal, limits } = goals[i], digits = decimals([tile.value], tile.unit)
      const amount = counting(context, format(now.value(i), digits, locale), goal, { ...limits, size: sizes[i] })
      const high = top + (usual - largest) / 2 + (largest - amount.size) * .92
      rise(context, amount, { x: x + padding, y: high, colour: ink, progress: arrival })
      if (tile.unit) {
        const unit = fit(context, tile.unit, { width: inner - amount.width - 18, size: Math.max(34, amount.size * .42), least: 22, weight: 500 })
        rise(context, unit, { x: x + padding + amount.width + 18, y: high + (amount.size - unit.size) * .92, colour: soft, progress: arrival })
      }
      if (tile.history) spark(context, line(tile.history, i, card.tiles.length, area, now), y + height - 8, colour, arrival)
    })
  })
}

/** The places of the visible points. New values glide, so they may lie outside for a moment. */
function line(history, i, tiles, { x, y, width, height }, now) {
  const count = Math.min(points, history.length), low = Math.min(...history), span = Math.max(...history) - low || 1
  const bottom = y + height * .94, high = height * .22, step = (width - 2 * padding) / (count - 1)
  return Array.from({ length: count }, (_, k) => {
    const value = now.value(tiles + i * points + points - count + k)
    return [x + padding + k * step, bottom - clamp((value - low) / span, 0, 1) * high]
  })
}
