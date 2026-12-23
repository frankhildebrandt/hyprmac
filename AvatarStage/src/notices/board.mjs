/**
 * Which notices are visible at any time, how far they have come in and in which row they stand. A call
 * is the moment that deserves attention: the arrival or a new kind.
 */
import { follow } from '../follow.mjs'
import { isSame } from '../same.mjs'

/** The share of its time that a notice still has. Every change begins it again, 0 seconds never end. */
const leftOf = ({ seconds }, age) => seconds ? Math.max(0, 1 - age / seconds) : 1

const arriving = .9, leaving = .55, moving = .6

function entry(notice, time) {
  const item = { notice, born: time, called: time, changed: time, presence: follow(0, arriving), row: follow(0, moving), progress: follow(notice.progress ?? 0, .8) }
  item.presence.go(1, time)
  return item
}

export function board() {
  const shown = new Map()

  function forget(time) {
    for (const [id, { gone }] of shown) if (time >= gone) shown.delete(id)
  }

  /** The last notice of the list is the newest. One that comes back while it leaves is a new one in the same place. */
  function set(list, time) {
    forget(time)
    for (const [id, item] of shown) {
      if (list.some(notice => notice.id === id)) continue
      item.presence.go(0, time, leaving)
      item.gone ??= time + leaving
    }
    list.forEach((notice, i) => {
      if (!shown.has(notice.id)) shown.set(notice.id, entry(notice, time))
      const item = shown.get(notice.id)
      if (item.notice.kind !== notice.kind || item.gone) item.called = time
      if (item.gone) item.progress = follow(notice.progress ?? 0, .8)
      if (item.gone || !isSame(item.notice, notice)) item.changed = time
      item.notice = notice
      item.gone = undefined
      item.presence.go(1, time, arriving)
      item.progress.go(notice.progress ?? 0, time)
      item.row.go(list.length - 1 - i, time)
    })
  }

  function at(time) {
    forget(time)
    return [...shown].map(([id, { notice, born, called, changed, presence, row, progress }]) => ({
      id, notice, age: time - born, call: time - called, left: leftOf(notice, time - changed), presence: presence.at(time), row: row.at(time), progress: progress.at(time),
    }))
  }
  return { set, at }
}
