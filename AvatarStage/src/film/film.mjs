/**
 * Draws a film picture by picture. The clock of the stage follows the film, however long a picture takes, and nothing
 * is filmed before it has loaded.
 */

/** The stage comes to rest before the film begins, in steps that let one change follow the other. */
const lead = 10, step = .3
/** Sums of times are not exact. */
const tolerance = 1e-6

export function film(live, encode) {
  let encoder, fps
  /** Changes whose picture belongs to a later portion. */
  const waiting = []

  /** A movie on the stage may need a moment for its picture of this time. */
  async function complete(time) {
    live.draw(time)
    if (await live.settled()) live.draw(time)
  }

  async function show(state, time) {
    live.draw(time)
    live.show(state, time)
    await live.settled()
  }

  /** Set up the stage as it is before the film. */
  async function open(state, format) {
    fps = format.fps
    live.resize(format.width, format.height)
    await show(state, 0)
    for (let time = step; time < lead; time += step) live.draw(time)
    await complete(lead)
    encoder = encode(format)
  }

  /** Film a portion. The changes are pairs of a state and its time in the film. The answer is what is compressed so far. */
  async function shoot(changes, first, count) {
    waiting.push(...changes)
    for (let index = first; index < first + count; index++) {
      const time = index / fps
      while (waiting.length && waiting[0][1] <= time + tolerance) {
        const [state, start] = waiting.shift()
        await show(state, lead + start)
      }
      await complete(lead + time)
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
