/**
 * What a figure does while nobody needs it. The figure brings its ways along: At every stop it pauses, sits down,
 * plays a gesture or an act of its own. Then it comes back to its mark and greets the audience with a smile. The time
 * alone decides what happens, so nothing has to be remembered.
 */
import { MathUtils } from 'three'
import { chain } from './chain.mjs'
import { gestures } from './gestures.mjs'
import { behind, getUp, inFront, seatOf, sitDown, stay } from './seat.mjs'
import { walk } from './walk.mjs'

const { clamp, lerp, smoothstep } = MathUtils
/** Without work for a long time. Somebody who only thinks for a moment is not left alone. */
const waiting = [120, 240], pausing = [8, 20], resting = [60, 120]
/** A stroll takes longer than a way with a goal. */
const leisurely = 1.6
/** The way to the back and to the front of the mark. */
export const depth = [-1.1, .3]
const nearest = .45, attempts = 12
/** An act of the figure needs this long to come and to go. */
export const fading = .5

/** Never during a talk or a film of it, nor while somebody may speak through the figure. Only in the usual framing, because the figure would walk out of the others. */
export const hasTime = ({ speech, microphone, mirror, display, deck, notices, camera }) =>
  !(speech || microphone || mirror || display || deck || notices?.length) && camera === 'auto'

/** The same questions always get the same answers from 0 to 1. */
const chance = (...numbers) =>
  MathUtils.euclideanModulo(Math.sin(numbers.reduce((sum, n, i) => sum + (n + 1) * (i * 78.2 + 12.9), 0)) * 43758.5, 1)

const stand = (place, duration, more = () => ({})) =>
  ({ duration, at: time => ({ ...place, phase: 0, stride: 0, ...more(time) }) })
const swell = (time, end, edge) => smoothstep(time, 0, edge) * (1 - smoothstep(time, end - edge, end))
const lengthOf = name => gestures[name].at(-1)[0]
const play = (place, name, more) => stand(place, lengthOf(name), time => ({ gesture: { name, seconds: time }, ...more?.(time) }))
const perform = (place, name, duration) =>
  stand(place, duration, time => ({ act: { name, time, amount: swell(time, duration, fading) } }))

/** A walk without haste. */
function stroll(from, to) {
  const way = walk(from, to)
  return { duration: way.duration * leisurely, at: time => way.at(time / leisurely) }
}

/** The way back to the mark. A figure that sits gets up first. */
export function comeHome(step, home) {
  const start = inFront(step)
  const up = step.seat ? [getUp(start, step.sit, step.seat.amount)] : []
  return roaming(chain([...up, walk(start, home)]))
}

/** While the figure is on its way, the camera shows the whole area. */
const roaming = part => ({ ...part, at: time => ({ ...part.at(time), isRoaming: time < part.duration }) })

/**
 * pastime is what the figure brings along: its ways, how long it waits before each and how it greets afterwards.
 * width is the furthest way to the left and right, space the limits of the room, and isClear tells whether a way is free.
 */
export function pastime(home, { pastime: { ways, wait = waiting, greetings = [] }, width, space, isClear }) {
  const parts = []

  const within = (value, least, most) => space ? clamp(value, space[least] + behind, space[most] - behind) : value
  const place = (x, z, turn) =>
    ({ x: within(home.x + x, 'minX', 'maxX'), z: within(home.z + z, 'minZ', 'maxZ'), yaw: home.yaw + turn })
  const isFree = (from, goal) => [from, home, seatOf(goal)].every(other => isClear(goal, other))

  /** A free place that is not too close and has room for a seat, or nothing. */
  function spot(from, ...seed) {
    for (let i = 0; i < attempts; i++) {
      const goal = place(
        lerp(-width, width, chance(...seed, i)), lerp(...depth, chance(...seed, i, 1)), lerp(-24, 24, chance(...seed, i, 2)))
      if (Math.hypot(goal.x - from.x, goal.z - from.z) > nearest && isFree(from, goal)) return goal
    }
  }

  /** The place the figure asks for, if it can get there. The mark itself is always free. */
  function asked([x, z], from) {
    if (!x && !z) return home
    const goal = place(clamp(x, -width, width), clamp(z, ...depth), 0)
    return isFree(from, goal) ? goal : undefined
  }

  /** What the figure does at a stop. After a gesture it stays there for a while. */
  function visit(goal, { act, seconds }, seed) {
    const during = usual => lerp(...seconds ?? usual, chance(seed, 7))
    if (act === 'sit') return [sitDown(goal), stay(goal, during(resting)), getUp(goal)]
    const pause = stand(goal, during(pausing))
    if (act in gestures) return [play(goal, act), pause]
    return [act ? perform(goal, act, pause.duration) : pause]
  }

  /** One of the ways of the figure. A stop that is not free is left out. */
  function outing(n) {
    const way = []
    let last = home, isAway = false
    ways[n % ways.length].forEach((stop, i) => {
      const goal = stop.at ? asked(stop.at, last) : spot(last, n, i)
      if (!goal) return
      way.push(stroll(last, goal), ...visit(goal, stop, n + i))
      isAway ||= goal !== home || stop.act === 'sit'
      last = goal
    })
    const whole = chain([...way, stroll(last, home)])
    return isAway ? roaming(whole) : whole
  }

  /** A smile comes and goes with the greeting. */
  function greet(n) {
    const name = greetings[n % greetings.length]
    return play(home, name, time => ({ smile: swell(time, lengthOf(name), fading) }))
  }

  const waitAt = n => stand(home, lerp(...wait, n ? chance(n, 6) : 0))
  const goOut = n => chain([outing(n), ...greetings.length ? [greet(n)] : []])

  /** The figure waits and goes out by turns. It only plans a way when it sets off, because the stage can still change until then. */
  function at(time) {
    for (let i = 0, start = 0; ; i++) {
      parts[i] ??= (i % 2 ? goOut : waitAt)(Math.floor(i / 2))
      if (time < start + parts[i].duration) return parts[i].at(time - start)
      start += parts[i].duration
    }
  }
  return { at }
}
