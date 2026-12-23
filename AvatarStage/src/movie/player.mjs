/**
 * Shows a movie by the clock. Each time has exactly one picture, whether the movie runs, jumps or
 * stands still. The decoder works a little ahead and only a few frames stay open.
 */
const ahead = .25, tolerance = 1e-4

export function player({ samples }, paint, createDecoder) {
  const times = samples.map(({ time }) => time).sort((a, b) => a - b)
  let decoder, frames = [], next = 0, position = 0, last, flushed, wake = () => {}

  function take(frame) {
    frames.push(frame)
    wake()
  }

  function rewind(index) {
    for (const frame of frames) frame.close()
    decoder?.close()
    decoder = createDecoder({ samples }, take)
    frames = []
    next = index
    last = undefined
    flushed = undefined
  }

  const frameAt = time => times.findLast(start => start <= time + tolerance) ?? times[0]
  const keyFor = time => Math.max(0, samples.findLastIndex(sample => sample.isKey && sample.time <= time + tolerance))

  /** After the end the decoder has given everything away and has to start again for an earlier time. */
  function follow(time) {
    const wanted = frameAt(time), key = keyFor(wanted)
    const isGone = wanted < (last ?? -1) - tolerance
    if (!decoder || isGone || key > next) rewind(key)
    position = wanted
  }

  const feed = () => decoder.decode(samples[next++])

  /** The decoder holds its last frames back until it knows that nothing follows. */
  function finish() {
    if (next === samples.length) flushed ??= decoder.flush()
    return flushed
  }

  const isReady = () => last === position || frames.some(({ time }) => time >= position - tolerance)

  /** Paint the newest frame that is due and let go of everything before it. */
  function show(time) {
    follow(time)
    while (next < samples.length && samples[next].time <= position + ahead) feed()
    finish()
    frames.sort((a, b) => a.time - b.time)
    const due = frames.filter(frame => frame.time <= position + tolerance)
    const newest = due.at(-1)
    if (!newest) return
    paint(newest)
    last = newest.time
    frames = frames.slice(due.length)
    for (const frame of due) frame.close()
  }

  /** Wait until the picture of the current time has been decoded. The answer tells whether it still has to be painted. */
  async function settled() {
    while (decoder && !isReady()) {
      if (next === samples.length) {
        await finish()
        break
      }
      const arrival = new Promise(resolve => { wake = resolve })
      feed()
      await Promise.race([arrival, new Promise(resolve => setTimeout(resolve, 5))])
    }
    return last !== position
  }

  function dispose() {
    for (const frame of frames) frame.close()
    decoder?.close()
    decoder = undefined
    frames = []
  }
  return { show, settled, dispose }
}
