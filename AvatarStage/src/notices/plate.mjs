/** The face of one notice on its own canvas. */
import { liveTexture } from '../live.mjs'
import { apart, glowing, ink, soft } from '../cards/style.mjs'
import { fit, heightOf, rise } from '../cards/text.mjs'
import { colours, sign } from './sign.mjs'

export const width = 1280, height = 340
const rim = 34, round = 46

/** How far a value has come on its way between two ends, from 0 to 1. */
const ramp = (value, from, to) => Math.min(1, Math.max(0, (value - from) / (to - from)))

function glass(context, colour) {
  const outline = () => {
    context.beginPath()
    context.roundRect(rim, rim, width - 2 * rim, height - 2 * rim, round)
  }
  const depth = context.createLinearGradient(0, rim, width, height)
  depth.addColorStop(0, 'rgba(13,38,56,.95)')
  depth.addColorStop(1, 'rgba(5,14,23,.93)')
  outline()
  context.fillStyle = depth
  context.fill()
  glowing(context, colour, 30, faint => {
    outline()
    context.strokeStyle = faint(colour)
    context.lineWidth = 4
    context.stroke()
  })
}

/** A light that runs once along the upper edge when the notice arrives. */
function glint(context, colour, age) {
  const t = ramp(age, .5, 1.7)
  if (!t || t === 1) return
  const x = rim + t * (width - 2 * rim), light = context.createRadialGradient(x, rim, 0, x, rim, 190)
  light.addColorStop(0, '#ffffff')
  light.addColorStop(.2, colour + 'aa')
  light.addColorStop(1, colour + '00')
  apart(context, () => {
    context.beginPath()
    context.roundRect(rim, rim, width - 2 * rim, height - 2 * rim, round)
    context.clip()
    context.globalAlpha = Math.sin(t * Math.PI)
    context.fillStyle = light
    context.fillRect(rim, rim, width, 26)
  })
}

/** The ring closes when the notice arrives and then runs out with its time. */
function badge(context, kind, colour, age, left) {
  const middle = [178, height / 2], radius = 66, pulse = Math.max(0, 1 - Math.abs(ramp(age, .45, 1.6) - .5) * 2)
  context.strokeStyle = colour
  context.lineWidth = 4
  apart(context, () => {
    context.globalAlpha = pulse * .7
    context.beginPath()
    context.arc(...middle, radius + 30 * ramp(age, .45, 1.6), 0, 7)
    context.stroke()
  })
  context.fillStyle = colour + '2e'
  context.beginPath()
  context.arc(...middle, radius, 0, 7)
  context.fill()
  context.strokeStyle = colour + '44'
  context.stroke()
  glowing(context, colour, 22, faint => {
    context.strokeStyle = faint(colour)
    context.beginPath()
    context.arc(...middle, radius, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * Math.min(left, ramp(age, .15, .8)))
    context.stroke()
    sign(context, kind, middle, 62, ramp(age, .5, 1.1))
  })
}

function bar(context, colour, progress) {
  const x = 290, y = height - 82, long = width - x - 92
  context.fillStyle = 'rgba(157,180,198,.25)'
  context.beginPath()
  context.roundRect(x, y, long, 12, 6)
  context.fill()
  glowing(context, colour, 20, faint => {
    context.fillStyle = faint(colour)
    context.beginPath()
    context.roundRect(x, y, Math.max(12, long * progress), 12, 6)
    context.fill()
  })
}

/** Both texts in the largest size at which everything has room. Only the very longest ones lose their end. */
function words(context, title, text, room) {
  const least = .56, block = (content, size, weight, lines) => fit(context, content, { width: width - 290 - 90, size, least: size, weight, lines })
  for (let scale = 1; ; scale *= .96) {
    const isLast = scale * .96 < least
    const head = block(title, 62 * scale, 700, 2), body = text && block(text, 44 * scale, 400, isLast ? 4 : 9)
    const high = heightOf(head) + (body ? 8 + heightOf(body) : 0)
    if (isLast || high <= room && !head.isCut && !body?.isCut) return { head, body, high }
  }
}

function paint(context, { notice: { title, text, kind, progress }, age, progress: shownProgress, call, left }) {
  const colour = colours[kind], hasBar = progress !== undefined
  context.clearRect(0, 0, width, height)
  glass(context, colour)
  glint(context, colour, call)
  badge(context, kind, colour, call, left)
  const below = hasBar ? 34 : 0, { head, body, high } = words(context, title, text, hasBar ? 206 : 216)
  const y = (height - high - below) / 2
  rise(context, head, { x: 290, y, colour: ink, progress: ramp(age, .3, .9) })
  if (body) rise(context, body, { x: 290, y: y + heightOf(head) + 8, colour: soft, progress: ramp(age, .42, 1.05) })
  if (hasBar) bar(context, colour, shownProgress)
}

/** The ring runs out in this many steps, so that a waiting notice is seldom painted. */
const steps = 180
const browserCanvas = () => Object.assign(document.createElement('canvas'), { width, height })

/** It is painted again only when something on it has changed. The sign draws itself with every call. */
export function plate(createCanvas = browserCanvas) {
  const canvas = createCanvas(), context = canvas.getContext('2d')
  const texture = liveTexture(canvas)
  texture.anisotropy = 4
  let last
  function draw(item) {
    const { notice, age, progress, call } = item, left = Math.ceil(item.left * steps) / steps
    const key = JSON.stringify([notice, Math.min(age, 2), progress, Math.min(call, 2), left])
    if (key === last) return
    last = key
    paint(context, { ...item, left })
    texture.needsUpdate = true
  }
  return { texture, draw, dispose: () => texture.dispose() }
}
