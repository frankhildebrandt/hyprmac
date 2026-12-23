/** Play the requested mark, mood, gestures and words. A gesture from before the first state is over. Every value follows from the clock that is passed in. */
import { MathUtils } from 'three'
import { cues } from './cue.mjs'
import { speaker } from '../speech/speaker.mjs'
import { effort, gestureAt } from './gestures.mjs'
import { idle } from './idle.mjs'
import { temper } from './mood.mjs'
import { add, blend, bounded, rest } from './pose.mjs'
import { talk } from './talk.mjs'
import { gait, walk } from './walk.mjs'

const crossfade = .22

export function performer() {
  const isNew = cues(), speech = speaker(), mood = temper()
  let route = walk({ x: 0, z: 0, yaw: 0 }, { x: 0, z: 0, yaw: 0 })
  let mark, gesture, before = rest, departed = 0, started = 0

  const acting = time => gestureAt(gesture?.name, time - started) ?? rest
  const blended = time => blend(before, acting(time), MathUtils.smoothstep(time - started, 0, crossfade))

  function set(next, time, said) {
    speech.set(said, time)
    mood.set(next.mood, time)
    const first = mark === undefined
    const place = next.x + '/' + next.z + '/' + next.yaw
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

  /** A feeling is an offset that passes, for example the answer to a notice. */
  function at(time, feeling = {}) {
    const step = route.at(time - departed)
    const busy = effort(gesture?.name, time - started), words = speech.at(time)
    const calm = (1 - busy) * (1 - step.stride) * (1 - (words?.strength ?? 0))
    const quiet = [idle(time, calm), mood.at(time), feeling, gait(step)].reduce(add, blended(time))
    const pose = words ? add(quiet, talk(words, busy)) : quiet
    return { pose: { ...bounded(pose), visemes: words?.visemes ?? {} }, step, busy, words }
  }
  return { set, at }
}
