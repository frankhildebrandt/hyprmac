/** Play the requested mark, mood, gestures and words. A gesture from before the first state is over. Every value follows from the clock that is passed in. */
import { MathUtils } from 'three'
import { cues } from './cue.mjs'
import { hearing } from '../speech/hearing.mjs'
import { speaker } from '../speech/speaker.mjs'
import { effort, gestureAt } from './gestures.mjs'
import { idle } from './idle.mjs'
import { mirror, mirrored } from './mirror.mjs'
import { moods, temper } from './mood.mjs'
import { comeHome, fading, pastime } from './pastime.mjs'
import { add, blend, bounded, rest, scaled } from './pose.mjs'
import { seated } from './seat.mjs'
import { talk } from './talk.mjs'
import { gait, walk } from './walk.mjs'

const crossfade = .22

const placeOf = ({ x, z, yaw }) => [x, z, yaw].join('/')

export function performer() {
  const isNew = cues(), speech = speaker(), ear = hearing(), mood = temper(), face = mirror()
  let route = walk({ x: 0, z: 0, yaw: 0 }, { x: 0, z: 0, yaw: 0 })
  let mark, gesture, before = rest, departed = 0, started = 0, home, leisure, leisureStart = 0, ending

  /** Where the figure is and what it does there, if it has nothing else to do. */
  const stepAt = time => leisure && time >= leisureStart ? leisure.at(time - leisureStart) : route.at(time - departed)

  const acting = time => {
    const own = stepAt(time).gesture
    return (own ? gestureAt(own.name, own.seconds) : gestureAt(gesture?.name, time - started)) ?? rest
  }
  const blended = time => blend(before, acting(time), MathUtils.smoothstep(time - started, 0, crossfade))

  /** An act of its own that was interrupted fades. */
  function withAct(step, time) {
    const gone = time - ending?.since
    if (step.act || !(gone < fading)) return step
    const amount = ending.amount * (1 - MathUtils.smoothstep(gone, 0, fading))
    return { ...step, act: { name: ending.name, time: ending.time + gone, amount } }
  }

  /** Whatever the figure does for itself ends here. It hurries back to its mark. */
  function call(next, time) {
    const step = stepAt(time)
    if (!leisure || time < leisureStart) return
    if (step.gesture) {
      before = blended(time)
      gesture = undefined
      started = time
    }
    leisure = undefined
    if (step.act) ending = { ...step.act, since: time }
    if (!step.isRoaming) return
    route = comeHome(step, next)
    mark = placeOf(next)
    departed = time
  }

  /** New work calls the figure back. */
  function set(next, time, said) {
    home = { x: next.x, z: next.z, yaw: next.yaw }
    call(home, time)
    speech.set(said, time)
    mood.set(next.mood, time)
    const first = mark === undefined
    const place = placeOf(next)
    if (place !== mark) {
      route = walk(first ? next : route.at(time - departed), next)
      mark = place
      departed = time
    }
    if (isNew(next.gesture)) {
      before = blended(time)
      gesture = next.gesture
      started = time
    }
  }

  /** From now on the figure has no work. ground tells what it likes to do and where it may walk. Without a pastime it stays. */
  function roam(ground, time) {
    call(home, time)
    leisure = ground.pastime && pastime(home, ground)
    leisureStart = Math.max(time, departed + route.duration)
  }

  /** Somebody speaks through the figure. It does not repeat its own voice, which the microphone also hears. */
  const hear = (visemes, time) => ear.hear(speech.at(time) ? {} : visemes, time)

  /** A feeling is an offset that passes, for example the answer to a notice. */
  function at(time, feeling = {}) {
    const step = withAct(stepAt(time), time), own = step.gesture
    const busy = own ? effort(own.name, own.seconds) : effort(gesture?.name, time - started), words = speech.at(time), heard = ear.at(time), seen = face.at(time)
    const calm = (1 - busy) * (1 - step.stride) * (1 - Math.max(words?.strength ?? 0, heard?.strength ?? 0, seen?.strength ?? 0))
    const quiet = [idle(time, calm), mood.at(time), feeling, gait(step), seated(step), scaled(moods.happy, step.smile ?? 0)].reduce(add, blended(time))
    const spoken = [words, heard].filter(Boolean).reduce((pose, voice) => add(pose, talk(voice, busy)), quiet)
    const visemes = words?.visemes ?? heard?.visemes ?? {}
    return { pose: { ...bounded(mirrored(spoken, seen)), visemes }, step, busy, words, mirroring: seen?.strength ?? 0 }
  }
  return { set, roam, hear, follow: face.follow, at }
}
