/** A figure made of the recording of a real person, who sits behind a desk or stands on the floor. */
import { MathUtils } from 'three'
import { loadClip } from '../movie/clip.mjs'
import { booth } from './booth.mjs'
import { stand } from './stand.mjs'

const { clamp } = MathUtils

/** The last start of the recording: play begins with its first picture and seek with a chosen one. */
const startOf = ({ play, seek }) => seek.since <= play.since ? { since: seek.since, from: seek.values.at } : { since: play.since, from: 0 }

/** The moment of the recording. It waits at the beginning until somebody starts it and stays at a pause or its end. */
function playhead(seconds) {
  let start, skipped = 0, isPaused = false

  function at(time, calls) {
    const { since, from } = startOf(calls), { pause } = calls
    if (!Number.isFinite(since)) return 0
    if (Math.abs(time - since - (start ?? Infinity)) > 1e-3) [start, skipped] = [time - since, 0]
    isPaused = pause.since <= since
    return clamp(from + Math.max(0, since - (isPaused ? pause.since : 0) - skipped), 0, seconds)
  }

  /** The stage has moved on by these seconds, but the recording has not. */
  function postpone(seconds) { if (!isPaused) skipped += seconds }
  return { at, postpone }
}

export async function presenter(url, outline, load = loadClip) {
  let fault
  const movie = await load(url, error => { fault = error })
  const { width, height } = movie.image, { hasDesk } = outline, head = playhead(movie.seconds)
  const { place, update, root, height: tall, reach } = booth(movie, { hasDesk })
  place(stand({ ...outline, aspect: width / (height / 2) }))

  function show(input, time) {
    if (fault) throw fault
    movie.play(head.at(time, input.calls))
    update(input, time)
  }
  return { root, update: show, height: tall, reach, settled: movie.settled, postpone: head.postpone }
}
