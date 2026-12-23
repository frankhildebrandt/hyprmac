/** Parts of a way, one after the other. Each part has a duration and tells its step at every time of its own. */
export function chain(parts) {
  let duration = 0
  const list = parts.map(part => ({ part, start: duration, end: duration += part.duration }))
  return {
    duration,
    at(time) {
      const { part, start } = list.find(({ end }) => time < end) ?? list.at(-1)
      return part.at(Math.min(time - start, part.duration))
    },
  }
}
