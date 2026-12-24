/**
 * A cut to another scene. The stage goes through all changes while nobody looks, so that everything has loaded and
 * come to rest in the next picture.
 */

/** Seconds until everything rests, in steps that let one change follow the other. */
export const rest = 10
export const step = .3

/** Go through the time without a picture. The answer is the time at the end. */
export function settle(live, start) {
  for (let time = start; time < start + rest; time += step) live.draw(time)
  return start + rest
}

/** The scene without what begins in its first picture: a new gesture, a new effect and new words. */
function prepared(state, before) {
  const speech = state.speech?.serial === before.speech?.serial ? state.speech : undefined
  return { ...state, speech, effect: before.effect, avatar: { ...state.avatar, gesture: before.avatar.gesture } }
}

export function cutter(live) {
  let last

  /** Every cut has its own number. */
  const isCut = state => Boolean(last && state.cut && state.cut !== last.cut)

  /** Show a state and wait until it has loaded. The answer is the time of the stage afterwards, which a cut moves on. */
  async function show(state, time) {
    const before = last, cuts = isCut(state)
    last = state
    live.show(cuts ? prepared(state, before) : state, time)
    await live.settled()
    if (!cuts) return time
    const end = settle(live, time)
    live.postpone(rest)
    live.show(state, end)
    await live.settled()
    return end
  }
  return { show, isCut }
}
