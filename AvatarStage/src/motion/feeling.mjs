/** A passing expression that answers a notice. It borrows the face of a mood. */
import { MathUtils } from 'three'
import { moods } from './mood.mjs'
import { scaled } from './pose.mjs'

const { smoothstep } = MathUtils
const lasting = 3.6
const answers = {
  info: ['curious', .5], message: ['happy', .8], success: ['happy', 1.1],
  warning: ['serious', .9], error: ['sad', .8], reminder: ['curious', .9],
}

/** The offset for the pose some seconds after the notice has called, or nothing when it has passed. */
export function feeling(kind, seconds) {
  if (seconds < 0 || seconds >= lasting) return undefined
  const [mood, strength] = answers[kind]
  return scaled(moods[mood], strength * smoothstep(seconds, .3, .9) * (1 - smoothstep(seconds, lasting - 1.1, lasting)))
}
