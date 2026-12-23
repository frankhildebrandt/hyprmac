/** Recognise a new request to play something once. One from before the first state or a reset is over. */
export function cues() {
  let serial
  return function isNew(cue) {
    const last = serial
    serial = cue?.serial ?? 0
    return Boolean(cue) && last !== undefined && serial !== last
  }
}
