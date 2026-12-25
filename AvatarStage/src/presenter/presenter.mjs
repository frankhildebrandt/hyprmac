/** A figure made of the recording of a real person, who sits behind a desk or stands on the floor. */
import { Group, MathUtils } from 'three'
import { body } from '../camera.mjs'
import { loadClip } from '../movie/clip.mjs'
import { desk, reach } from './desk.mjs'
import { person } from './person.mjs'
import { stand } from './stand.mjs'

const { clamp, degToRad, lerp, smoothstep } = MathUtils
const tall = 1.5
/** Seconds from one look to the other. */
const change = .8
const isHologram = ({ style }) => Number(style === 'hologram')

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
  const { width, height } = movie.image, place = stand({ ...outline, aspect: width / (height / 2) })
  const root = new Group(), front = new Group(), { mesh, draw } = person(movie, place), head = playhead(movie.seconds)
  front.name = 'Front'
  front.add(mesh)
  if (place.hasDesk) front.add(desk())
  root.add(front)
  const wide = place.hasDesk ? reach : undefined
  root.userData.space = body({ x: 0, z: 0, reach: wide }, tall)

  /** A picture has only one side, so it does not turn with the figure. */
  function update({ step, calls }, time) {
    if (fault) throw fault
    const { look } = calls
    front.rotation.y = -degToRad(step.yaw)
    movie.play(head.at(time, calls))
    draw(lerp(isHologram(look.previous), isHologram(look.values), smoothstep(look.since, 0, change)), time)
  }
  return { root, update, height: tall, reach: wide, settled: movie.settled, postpone: head.postpone }
}
