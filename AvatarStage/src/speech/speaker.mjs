/** What the figure says at any time. The state brings the phrases with their times, every speech runs once. */
import { MathUtils } from 'three'
import { cues } from '../motion/cue.mjs'
import { closed, readout } from './readout.mjs'

const { clamp, smoothstep } = MathUtils
const ease = .22, fading = .4

/** The times of the words as shares of their phrase. */
const shares = ({ words, start, end }) =>
  words?.map(word => [word.start, word.end].map(time => (time - start) / (end - start)))

export function speaker() {
  const isNew = cues()
  let phrases, isCaptioned, start = 0, stopped = Infinity

  function set(speech, time) {
    if (isNew(speech)) {
      phrases = speech.phrases.map(phrase => ({ ...phrase, readout: readout(phrase.text, shares(phrase)) }))
      isCaptioned = speech.subtitles !== false
      start = time
      stopped = Infinity
    } else if (!speech) stopped = Math.min(stopped, time)
  }

  /** The phrase stays visible until the next one starts. The strength tells how much the figure is talking. */
  function at(time) {
    const age = time - start, end = Math.min(stopped - start, phrases?.at(-1)?.end ?? 0) + fading
    if (!phrases?.length || age >= end) return undefined
    const index = Math.max(0, phrases.findLastIndex(phrase => phrase.start <= age))
    const { text, start: from, end: to, readout } = phrases[index]
    const presence = 1 - smoothstep(age, end - fading, end)
    const strength = smoothstep(age, from, from + ease) * (1 - smoothstep(age, to - ease, to)) * presence
    const { mouth, visemes, word } = age < from || age >= to ? { ...closed, word: readout.words.length } : readout.at((age - from) / (to - from))
    return {
      index, text, isCaptioned, words: readout.words, word, presence, strength, seconds: Math.max(0, age - from), length: to - from,
      mouth: [mouth[0] * strength, 1 + (mouth[1] - 1) * strength],
      visemes: Object.fromEntries(Object.entries(visemes).map(([name, weight]) => [name, clamp(weight * strength, 0, 1)])),
    }
  }
  return { set, at }
}
