/** Show effects. Each request plays once, and several can overlap. Every picture follows from the clock. */
import { Box3 } from 'three'
import { cues } from '../motion/cue.mjs'
import { confetti } from './confetti.mjs'
import { fireworks } from './fireworks.mjs'
import { pageOf } from './page.mjs'
import { snow, snowing } from './snow.mjs'
import { sparkle } from './sparkle.mjs'
import { dusk, searching, spotlight } from './spotlight.mjs'

/** Particles that live in the room only while they are visible. */
const particles = { confetti, fireworks, sparkle, snow }
/** The light that is left while something glows. */
const dusks = { fireworks: .42, sparkle: .6, snow: .6 }
export const durations = { confetti: 7, fireworks: 6.5, sparkle: 4.5, pulse: 3.6, spotlight: searching, beam: 1, snow: snowing + 7.5 }

export function effects(scene) {
  const isNew = cues()
  let running = []

  /** Returns the name of an effect that begins now. */
  function set(cue, time) {
    if (!isNew(cue)) return undefined
    running.push({ name: cue.name, start: time })
    return cue.name
  }

  function end({ cloud }) {
    if (!cloud) return
    scene.remove(cloud.object)
    cloud.dispose()
  }

  const isOver = (effect, time) => time >= effect.start + durations[effect.name]

  /** A cloud of particles is made for the framing in which it starts. The screen is the room that the display takes. */
  function draw(time, camera, subject, pixels, screen = new Box3()) {
    for (const effect of running.filter(effect => isOver(effect, time))) end(effect)
    running = running.filter(effect => !isOver(effect, time))
    for (const effect of running) {
      const create = particles[effect.name]
      if (!create) continue
      if (!effect.cloud) {
        effect.cloud = create(camera, subject)
        scene.add(effect.cloud.object)
      }
      effect.cloud.draw(time - effect.start, pixels, pageOf(screen, camera))
    }
  }

  function age(name, time) {
    const latest = running.findLast(effect => effect.name === name && !isOver(effect, time))
    return latest && time - latest.start
  }

  const pulse = time => age('pulse', time)

  /** Glowing effects need a darker room, the spotlight changes the lamps as well. */
  function light(room, time, subject) {
    const search = age('spotlight', time)
    let shown = room
    for (const [name, level] of Object.entries(dusks)) {
      const seconds = age(name, time)
      if (seconds !== undefined) shown = dusk(shown, seconds, durations[name], level)
    }
    return search === undefined ? shown : spotlight(shown, search, subject)
  }
  return { set, draw, pulse, light }
}
