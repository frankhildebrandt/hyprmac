/** Boxes with links between them, for a process or an architecture. Light runs along active links. */
import { MathUtils } from 'three'
import { plan } from './plan.mjs'
import { ratings } from './rating.mjs'
import { apart, glowing, ink, soft } from './style.mjs'
import { heightOf, rise } from './text.mjs'

const { clamp } = MathUtils
const names = Object.keys(ratings), speed = 260, distance = 190

/** The shares of the ratings of every box, followed by whether a link is active. */
export const values = ({ flow: { nodes, links } }) =>
  [...nodes.flatMap(({ rating }) => names.map(name => Number(name === rating))), ...links.map(link => Number(Boolean(link.active)))]

/** Running light needs more pictures per second than a card that only breathes. */
export const pace = ({ flow: { links } }) => links.some(link => link.active) ? 30 : undefined

export const areas = (context, { flow }, box) => plan(context, flow, box).boxes.map(({ x, y, width, height }) => ({ x, y, width, height }))

const channels = colour => [1, 3, 5].map(i => parseInt(colour.slice(i, i + 2), 16))

/** The colour of a box between the usual one and those of its ratings. */
function tint(usual, shares) {
  const rest = Math.max(0, 1 - shares.reduce((sum, share) => sum + share, 0)), parts = [[usual, rest], ...names.map((name, k) => [ratings[name], shares[k]])]
  return '#' + [0, 1, 2].map(i => Math.round(clamp(parts.reduce((sum, [colour, share]) => sum + channels(colour)[i] * share, 0), 0, 255)).toString(16).padStart(2, '0')).join('')
}

const outlines = {
  box: (context, { x, y, width, height }) => context.roundRect(x, y, width, height, 20),
  round: (context, { x, y, width, height }) => context.roundRect(x, y, width, height, height / 2),
  decision(context, { x, y, width, height }) {
    const slope = Math.min(width * .14, height / 2), middle = y + height / 2
    const corners = [[x, middle], [x + slope, y], [x + width - slope, y], [x + width, middle], [x + width - slope, y + height], [x + slope, y + height]]
    corners.forEach(([left, top], i) => i ? context.lineTo(left, top) : context.moveTo(left, top))
    context.closePath()
  },
  store(context, { x, y, width, height }) {
    const lid = height * .1, middle = x + width / 2
    context.ellipse(middle, y + lid, width / 2, lid, 0, Math.PI, 2 * Math.PI)
    context.ellipse(middle, y + height - lid, width / 2, lid, 0, 0, Math.PI)
    context.closePath()
  },
}

function pane(context, shape, area, colour) {
  const depth = context.createLinearGradient(0, area.y, 0, area.y + area.height)
  depth.addColorStop(0, colour + '3a')
  depth.addColorStop(1, colour + '14')
  Object.assign(context, { fillStyle: depth, strokeStyle: colour + 'b0', lineWidth: 3.5, lineJoin: 'round' })
  context.beginPath()
  outlines[shape](context, area)
  context.fill()
  context.stroke()
  if (shape !== 'store') return
  context.beginPath()
  context.ellipse(area.x + area.width / 2, area.y + area.height * .1, area.width / 2, area.height * .1, 0, 0, Math.PI)
  context.stroke()
}

function paintBox(context, { shape = 'box' }, { text, note, ...area }, colour, progress) {
  pane(context, shape, area, colour)
  const middle = area.x + area.width / 2, high = heightOf(text) + (note ? heightOf(note) : 0)
  const top = area.y + (area.height - high) / 2 + (shape === 'store' ? area.height * .07 : 0)
  rise(context, text, { x: middle, y: top, colour: ink, progress, align: 'center' })
  if (note) rise(context, note, { x: middle, y: top + heightOf(text), colour: soft, progress, align: 'center' })
}

function arrow(context, { point: [x, y], angle }, size) {
  apart(context, () => {
    context.translate(x, y)
    context.rotate(angle)
    context.beginPath()
    context.moveTo(size * .45, 0)
    context.lineTo(-size, size * .62)
    context.lineTo(-size, -size * .62)
    context.fill()
  })
}

/** Dots that run to the target. They appear at the source and go out before the tip. */
function lights(context, way, seconds, share, colour) {
  for (let place = seconds * speed % distance; place < way.length; place += distance) {
    const fade = clamp(Math.min(place, way.length - place) / 40, 0, 1) * share
    if (fade > .01) glowing(context, colour, 24, faint => {
      context.fillStyle = faint(ink, fade)
      context.beginPath()
      context.arc(...way.at(place).point, 7, 0, 7)
      context.fill()
    })
  }
}

/** The words of a level link between two boxes side by side stand above it, those of a link and its way back on both sides, the others on it. */
function paintLink(context, { way, isBeside, side, text }, { progress, active, colour, seconds }) {
  const line = active > .5 ? colour : soft
  Object.assign(context, { strokeStyle: line + '99', fillStyle: line, lineWidth: 4, lineJoin: 'round', lineCap: 'round' })
  context.beginPath()
  way.until(way.length * progress).forEach(([x, y], i) => i ? context.lineTo(x, y) : context.moveTo(x, y))
  context.stroke()
  arrow(context, way.at(way.length * progress), 20 * Math.min(1, progress * 3))
  if (active && progress === 1) lights(context, way, seconds, active, colour)
  if (!text) return
  const { point: [x, y], angle } = way.at(way.length / 2), slope = Math.abs(Math.sin(angle)), high = heightOf(text)
  const place = side && slope > .7 ? { x: x + side * 14, y: y - high / 2, align: side < 0 ? 'right' : 'left' }
    : { x, y: side > 0 ? y + high * .15 : y - high * (side || isBeside && slope < .2 ? 1.1 : .5), align: 'center' }
  rise(context, text, { ...place, colour: ink, progress: clamp(progress * 2 - 1, 0, 1), halo: '#0a1a27' })
}

export function paint(context, { flow, accent }, box, now) {
  const { boxes, links } = plan(context, flow, box), rated = names.length * boxes.length
  links.forEach((link, i) => {
    const progress = Math.min(now.arrival(link.from), now.arrival(link.to))
    if (!progress) return
    apart(context, () => {
      context.globalAlpha = Math.max(now.light(link.from), now.light(link.to)) * Math.min(1, progress * 3)
      paintLink(context, link, { progress, active: now.value(rated + i), colour: accent, seconds: now.seconds })
    })
  })
  boxes.forEach((area, i) => {
    const arrival = now.arrival(i)
    if (!arrival) return
    apart(context, () => {
      context.globalAlpha = arrival * now.light(i)
      const [x, y] = [area.x + area.width / 2, area.y + area.height / 2], scale = .8 + .2 * arrival
      context.translate(x * (1 - scale), y * (1 - scale))
      context.scale(scale, scale)
      paintBox(context, flow.nodes[i], area, tint(accent, names.map((_, k) => now.value(i * names.length + k))), arrival)
    })
  })
}
