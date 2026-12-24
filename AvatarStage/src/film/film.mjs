/**
 * Draws a film picture by picture. The clock of the stage follows the film, however long a picture takes, and nothing
 * is filmed before it has loaded.
 */
import { cutter, settle } from '../cut.mjs'

/** Sums of times are not exact. */
const tolerance = 1e-6

export function film(live, encode) {
  const scenes = cutter(live)
  let encoder, fps
  /** How far the stage is ahead of the film. It comes to rest before the beginning and at every cut. */
  let ahead = 0
  /** Changes whose picture belongs to a later portion. */
  const waiting = []

  /** A movie on the stage may need a moment for its picture of this time. */
  async function complete(time) {
    live.draw(time)
    if (await live.settled()) live.draw(time)
  }

  async function show(state, time) {
    live.draw(time)
    ahead += await scenes.show(state, time) - time
  }

  /** Set up the stage as it is before the film. */
  async function open(state, format) {
    fps = format.fps
    live.resize(format.width, format.height)
    await show(state, 0)
    ahead = settle(live, 0)
    await complete(ahead)
    encoder = encode(format)
  }

  /** Film a portion. The changes are pairs of a state and its time in the film. The answer is what is compressed so far. */
  async function shoot(changes, first, count) {
    waiting.push(...changes)
    for (let index = first; index < first + count; index++) {
      const time = index / fps
      while (waiting.length && waiting[0][1] <= time + tolerance) {
        const [state, start] = waiting.shift()
        await show(state, ahead + start)
      }
      await complete(ahead + time)
      await encoder.add(index)
    }
    return encoder.take()
  }

  /** The rest that is still on its way. */
  async function finish() {
    await encoder.finish()
    return encoder.take()
  }
  return { open, shoot, finish }
}
