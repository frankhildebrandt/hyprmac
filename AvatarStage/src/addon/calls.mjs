/** Remember when a call arrived. Calls from before the first sight or a reset count as finished. */
export function callClock() {
  const serials = {}, starts = {}

  function set(calls, time) {
    for (const [name, { serial }] of Object.entries(calls)) {
      if (serial === serials[name]) continue
      starts[name] = name in serials && serial > 0 ? time : -Infinity
      serials[name] = serial
    }
  }

  const at = (calls, time) => Object.fromEntries(Object.entries(calls).map(
    ([name, { values, previous }]) => [name, { values, previous, since: time - starts[name] }]))
  return { set, at }
}
