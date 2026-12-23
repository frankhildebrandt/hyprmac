/**
 * What a figure does while nobody needs it. It wanders about, looks around, sits down for a while, comes back to its
 * mark and smiles at the audience. The time alone decides what happens, so nothing has to be remembered.
 */
import { MathUtils } from 'three'
import { chain } from './chain.mjs'
import { gestures } from './gestures.mjs'
import { behind, getUp, inFront, seatOf, sitDown, stay } from './seat.mjs'
import { walk } from './walk.mjs'

const { clamp, lerp, smoothstep } = MathUtils
const waiting = [12, 22], pausing = [2, 4.5], resting = [13, 20]
/** The way to the back and to the front of the mark. */
const depth = [-1.1, .3]
const nearest = .45, attempts = 12
const thoughts = ['think', 'nod', 'shrug'], greetings = ['wave', 'welcome', 'cheer', 'wave']

/** The same questions always get the same answers from 0 to 1. */
const chance = (...numbers) =>
  MathUtils.euclideanModulo(Math.sin(numbers.reduce((sum, n, i) => sum + (n + 1) * (i * 78.2 + 12.9), 0)) * 43758.5, 1)

const pick = (list, share) => list[Math.floor(share * list.length)]
const stand = (place, duration, more = () => ({})) =>
  ({ duration, at: time => ({ ...place, phase: 0, stride: 0, ...more(time) }) })
const play = (place, name, more) => stand(place, gestures[name].at(-1)[0], time => ({ gesture: { name, seconds: time }, ...more?.(time) }))

/** The way back to the mark. A figure that sits gets up first. */
export function comeHome(step, home) {
  const start = inFront(step)
  const up = step.seat ? [getUp(start, step.sit, step.seat.amount)] : []
  return roaming(chain([...up, walk(start, home)]))
}

/** While the figure is on its way, the camera shows the whole area. */
const roaming = part => ({ ...part, at: time => ({ ...part.at(time), isRoaming: time < part.duration }) })

/**
 * width is the furthest way to the left and right, space the limits of the room, and isClear tells whether a way
 * is free. sits tells whether the figure can sit down.
 */
export function pastime(home, { width, sits, space, isClear }) {
  const parts = []

  const within = (value, least, most) => space ? clamp(value, space[least] + behind, space[most] - behind) : value

  /** A free place that is not too close and has room for a seat, or nothing. */
  function spot(from, ...seed) {
    for (let i = 0; i < attempts; i++) {
      const x = home.x + lerp(-width, width, chance(...seed, i)), z = home.z + lerp(...depth, chance(...seed, i, 1))
      const place = {
        x: within(x, 'minX', 'maxX'), z: within(z, 'minZ', 'maxZ'), yaw: home.yaw + lerp(-24, 24, chance(...seed, i, 2)),
      }
      const isFar = Math.hypot(place.x - from.x, place.z - from.z) > nearest
      if (isFar && [from, home, seatOf(place)].every(goal => isClear(place, goal))) return place
    }
  }

  function rest(place, seed) {
    return [sitDown(place), stay(place, lerp(...resting, chance(seed, 7))), getUp(place)]
  }

  function lookAround(place, seed) {
    const pause = stand(place, lerp(...pausing, chance(seed, 8)))
    return chance(seed, 9) < .5 ? [pause, play(place, pick(thoughts, chance(seed, 10)))] : [pause]
  }

  /** Several places in a row. At one of them the figure sits down. */
  function stroll(n) {
    const count = 3 + Math.round(chance(n, 3)), seat = Math.floor(chance(n, 4) * count), way = []
    let place = home
    for (let i = 0; i < count; i++) {
      const next = spot(place, n, i)
      if (!next) continue
      way.push(walk(place, next), ...(sits && i === seat ? rest(next, n) : lookAround(next, n + i)))
      place = next
    }
    return way.length ? [roaming(chain([...way, walk(place, home)]))] : []
  }

  /** A smile comes and goes with the greeting. */
  function greet(n) {
    const name = pick(greetings, chance(n, 5)), end = gestures[name].at(-1)[0]
    return play(home, name, time => ({ smile: smoothstep(time, 0, .5) * (1 - smoothstep(time, end - .6, end)) }))
  }

  const wait = n => stand(home, lerp(...waiting, n ? chance(n, 6) : 0))
  const goOut = n => chain([...stroll(n), greet(n)])

  /** The figure waits and goes out by turns. It only plans a way when it sets off, because the stage can still change until then. */
  function at(time) {
    for (let i = 0, start = 0; ; i++) {
      parts[i] ??= (i % 2 ? goOut : wait)(Math.floor(i / 2))
      if (time < start + parts[i].duration) return parts[i].at(time - start)
      start += parts[i].duration
    }
  }
  return { at }
}
