/** What the microphone hears of a voice. Unlike the words of a speech it arrives sound by sound, so nothing is known in advance. */
import { MathUtils } from 'three'
import { shapeOf } from './readout.mjs'

const { lerp, smoothstep } = MathUtils
/** The lips need this long for the next sound. */
const gliding = .06
/** The body joins in, waits through a short pause and then comes to rest. */
const joining = .3, pausing = .6, resting = .6

export function hearing() {
  let from = {}, to = {}, changed = 0
  let index = -1, began = 0, resumed = 0, before = 0, last = -Infinity

  const visemesAt = time => {
    const t = MathUtils.clamp((time - changed) / gliding, 0, 1), names = new Set([...Object.keys(from), ...Object.keys(to)])
    return Object.fromEntries([...names].map(name => [name, lerp(from[name] ?? 0, to[name] ?? 0, t)]).filter(([, weight]) => weight > 0))
  }
  const isLoud = () => Object.keys(to).length > 0
  const strengthAt = time => {
    const silence = isLoud() ? 0 : time - last
    return lerp(before, 1, smoothstep(time, resumed, resumed + joining)) * (1 - smoothstep(silence, pausing, pausing + resting))
  }

  /** A sound after a long pause begins a new phrase, for which the figure changes its hand. */
  function speak(time) {
    if (time - last <= pausing) return
    before = strengthAt(time)
    resumed = time
    if (before) return
    index++
    began = time
  }

  /** The weights of the mouth shapes from now on. Silence has none. */
  function hear(visemes, time) {
    from = visemesAt(time)
    if (isLoud()) last = time
    if (Object.keys(visemes).length) speak(time)
    to = visemes
    changed = time
  }

  /** Nothing as long as nobody speaks. */
  function at(time) {
    const strength = index < 0 ? 0 : strengthAt(time), visemes = visemesAt(time)
    if (!strength && !Object.keys(visemes).length) return undefined
    return { index, seconds: time - began, strength, mouth: shapeOf(visemes), visemes }
  }
  return { hear, at }
}
