/** Which notices are visible at any time, how far they have come in and in which row they stand. */
import { MathUtils } from 'three'

const { lerp, smootherstep } = MathUtils
const arriving = .9, leaving = .55, moving = .6

/** A value on its way to a goal. A new goal starts from the visible value. */
export function glide(value, seconds) {
  let from = value, to = value, start = 0, duration = seconds
  const at = time => lerp(from, to, smootherstep(time - start, 0, duration))
  function go(goal, time, within = seconds) {
    if (goal === to) return
    from = at(time)
    to = goal
    start = time
    duration = within
  }
  return { at, go }
}

function entry(notice, time) {
  const item = { notice, born: time, presence: glide(0, arriving), row: glide(0, moving), progress: glide(notice.progress ?? 0, .8) }
  item.presence.go(1, time)
  return item
}

export function board() {
  const shown = new Map()

  /** The last notice of the list is the newest. */
  function set(list, time) {
    for (const [id, item] of shown) {
      if (list.some(notice => notice.id === id)) continue
      item.presence.go(0, time, leaving)
      item.gone ??= time + leaving
    }
    list.forEach((notice, i) => {
      if (!shown.has(notice.id)) shown.set(notice.id, entry(notice, time))
      const item = shown.get(notice.id)
      item.notice = notice
      item.gone = undefined
      item.presence.go(1, time, arriving)
      item.progress.go(notice.progress ?? 0, time)
      item.row.go(list.length - 1 - i, time)
    })
  }

  function at(time) {
    for (const [id, { gone }] of shown) if (time >= gone) shown.delete(id)
    return [...shown].map(([id, { notice, born, presence, row, progress }]) => ({
      id, notice, age: time - born, presence: presence.at(time), row: row.at(time), progress: progress.at(time),
    }))
  }
  return { set, at }
}
