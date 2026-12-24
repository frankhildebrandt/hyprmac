/**
 * What the display shows at any time. Details of one slide can follow each other freely. Another
 * slide waits until the last two have finished blending, and only the latest request counts.
 */
import { MathUtils } from 'three'
import { glide, viewOf } from './layout.mjs'

const { lerp, smootherstep, smoothstep } = MathUtils
/** ProjectionCycle.swift knows the time of closing. */
const opening = 1.6, closing = 1.1, reaction = .9
/** Match the cue tolerance in film.mjs and ProjectionCycle across clock offsets. */
const tolerance = 1e-6
const durations = { dissolve: .8, wipe: 1.02, slide: 1.08, cut: 0 }
const middle = { x: .5, y: .5 }

const mix = (a, b, t) => Object.fromEntries(Object.keys(b).map(key => [key, lerp(a[key] ?? b[key], b[key], t)]))

/** The outline moves between two details of a slide, otherwise the old one fades first. */
function outline(from, point, t, sameSlide) {
  if (sameSlide && from.mark && point) return { mark: mix(from.mark, point, t), glow: lerp(from.glow, 1, t) }
  if (from?.mark && t < .4) return { mark: from.mark, glow: from.glow * (1 - t / .4), isOld: !sameSlide }
  return { mark: point, glow: point ? smoothstep(t, .55, 1) : 0 }
}

/** The share of a closing display that still needs its place in the picture. */
const visible = .35

/** For a moment the arm shows a slide that is new. */
const showing = age => .6 * smootherstep(age, .3, 1.1) * (1 - smootherstep(age, 1.9, 2.9))

/** The body turns to a slide and a little further to a detail. turning is the effort in the middle of the way, turned the share of it. */
function bodyAt(from, point, t, fade) {
  const start = from?.facing ?? 0, goal = point ? 1 : .8
  const isClosing = fade < 1, share = isClosing ? 1 - fade : t, way = isClosing ? goal : Math.abs(goal - start)
  return { facing: lerp(start, goal, t) * fade, turning: 4 * share * (1 - share) * Math.min(1, 2 * way), turned: share }
}

export function track() {
  let current, waiting, projection, opened = 0, closed

  const fadeAt = time => closed ? 1 - smootherstep(time - closed.time, 0, closing) : 1

  function sample(time) {
    const { slide, from, outgoing } = current
    const { source, texture, side, size, point } = slide
    const age = Math.max(0, time - current.start), fade = fadeAt(time)
    const reveal = MathUtils.clamp(((closed?.time ?? time) - opened) / opening, 0, 1)
    const retire = closed ? MathUtils.clamp((time - closed.time) / closing, 0, 1) : 0
    const lens = smoothstep(reveal, 0, .18)
    const alpha = (.75 * lens + .25 * smoothstep(reveal, 0, 1)) * fade
    const t = smootherstep(age, 0, reaction)
    const sameSlide = from?.source === source
    const view = sameSlide ? glide(from.view, current.view, t) : current.view
    const { mark, glow, isOld } = outline(from, point, t, sameSlide)
    const rest = 1 - (point ? .65 : 1) * smootherstep(age, 2, 3)
    return {
      source, texture, side, size, view, mark, outgoing, effect: current.effect,
      projection, opened, reveal, retire, alpha, lamp: lens * (1 - smoothstep(retire, .84, 1)),
      takesRoom: Boolean(waiting) || fade > visible,
      markView: isOld ? from.view : view, glow: glow * fade,
      fraction: outgoing ? smootherstep(age, 0, current.duration) : 1,
      goal: mix(from?.goal ?? middle, { x: point?.x ?? .5, y: point?.y ?? .5 }, t),
      strength: Math.max(lerp(from?.strength ?? 0, point ? 1 : 0, t), sameSlide || point ? 0 : showing(age)) * fade,
      ...bodyAt(from, point, t, fade),
      look: lerp(from?.look ?? 0, rest, smootherstep(age, 0, .5)) * fade,
    }
  }

  function begin(slide, time) {
    const from = current && sample(time)
    if (!current) {
      opened = time
      projection = slide.projection ?? 'unfold'
    }
    const effect = slide.transition ?? 'dissolve'
    const duration = from && from.source !== slide.source ? durations[effect] : 0
    const outgoing = duration ? { texture: from.texture, view: from.view } : undefined
    current = { slide, from, outgoing, effect, duration, start: time, view: viewOf(slide.point, slide.zoom) }
  }

  function close(time) {
    if (current && !closed) closed = { time }
  }

  function advance(time) {
    if (!current) return
    const end = closed ? closed.time + closing : current.start + current.duration
    if (time + tolerance < end) return
    if (closed) current = closed = undefined
    else current.outgoing = undefined
    if (!waiting) return
    const next = waiting
    waiting = undefined
    begin(next, end)
    advance(time)
  }

  /** Begin withdrawal at the cue, even if the replacement has not loaded yet. */
  function prepare(slide, time) {
    advance(time)
    if (current && slide?.side !== current.slide.side) close(time)
    if (waiting && keyOf(waiting) !== keyOf(slide)) waiting = undefined
  }

  const keyOf = slide => slide && JSON.stringify([slide.source, slide.side, slide.size, slide.zoom, slide.point])

  function set(slide, time) {
    advance(time)
    const requested = waiting ?? (closed ? undefined : current?.slide)
    if (keyOf(slide) === keyOf(requested)) {
      if (waiting) waiting = slide
      return
    }
    waiting = undefined
    if (!slide) return close(time)
    if (current && slide.side !== current.slide.side) close(time)
    if (closed || current?.outgoing) waiting = slide
    else begin(slide, time)
  }

  function at(time) {
    advance(time)
    return current && sample(time)
  }

  const uses = texture =>
    [current?.slide.texture, current?.outgoing?.texture, waiting?.texture].includes(texture)
  return { set, at, uses, prepare }
}
