/**
 * One place for an exchangeable item and the calls of its functions. A failing add-on is reported
 * and never stops the stage. With a light, such as a beam or the wall behind a room, the items change in it, but only
 * once isDrawn tells that somebody sees them.
 */
import { Box3 } from 'three'
import { castOnFloor } from '../room/shadow.mjs'
import { callClock } from './calls.mjs'
import { free } from './free.mjs'

export function holder({ create, parent, report, initial, light, onDrop, isDrawn = false }) {
  let wanted, shown, item = initial, failed = false, coming, isLoading = false, generation = 0
  const bounds = new Box3(), shade = new Box3()
  show(initial)

  /** The initial item can come back and stays in memory. */
  function drop(gone) {
    if (!gone || gone === initial) return
    onDrop?.(gone)
    free(gone.root)
  }

  function show(next, choice = wanted) {
    item?.root.removeFromParent()
    drop(item)
    item = next
    shown = choice
    failed = false
    bounds.makeEmpty()
    shade.makeEmpty()
    if (!item) return
    bounds.setFromObject(item.root)
    shade.copy(castOnFloor(item.root))
    parent.add(item.root)
  }

  function change(next) {
    if (coming && coming.next !== item) drop(coming.next)
    if (light && isDrawn) coming = { next, choice: wanted }
    else show(next)
  }

  /** The last item closes in the light before the next one opens. Comes before calls, which belong to the shown item. */
  function advance(time) {
    isDrawn = true
    if (!light) return
    if (coming && item) light.leave(time)
    if (coming && (!item || light.isClosed(time))) {
      if (coming.next !== item) show(coming.next, coming.choice)
      coming = undefined
      light.arrive(time)
    }
    light.draw(time, bounds)
  }

  /** The same item goes and comes back in the light. */
  function again() {
    if (item) coming ??= { next: item, choice: shown }
  }

  /** Nothing follows the item any more. One that still loads is freed when it arrives. */
  function forget() {
    if (coming && coming.next !== item) drop(coming.next)
    coming = wanted = undefined
  }

  /** The item closes in the light. */
  function leave(time) {
    forget()
    light.leave(time)
  }

  function remove() {
    forget()
    drop(item)
  }

  /** What was shown before stays until the next item has loaded or failed. */
  async function load(source) {
    const request = ++generation
    const isWanted = () => request === generation && source === wanted?.source
    isLoading = Boolean(source)
    try {
      const next = source ? await create(source) : initial
      if (isWanted()) change(next)
      else drop(next)
    } catch (error) {
      if (wanted) report(source, error)
    }
    if (isWanted()) isLoading = false
  }

  /** Versions of the same add-on share their calls. The shown item keeps its own until the next has loaded. */
  function set({ addon, source, space, calls = {} }, time) {
    const last = wanted
    const clock = last?.addon === addon ? last.clock : callClock()
    clock.set(calls, time)
    wanted = { addon, source, space, calls, clock }
    if (shown?.source === source) shown = wanted
    if (coming && coming.choice.source === source) coming.choice = wanted
    if (last?.source !== source) return load(source)
  }

  const calls = time => shown ? shown.clock.at(shown.calls, time) : {}

  /** After an error the item keeps its last look. */
  function update(input, time) {
    if (failed || !item?.update) return
    try {
      item.update(input, time)
    } catch (error) {
      fail(error)
    }
  }

  function fail(error) {
    failed = true
    report(shown.source, error)
  }
  return { set, advance, calls, update, fail, again, leave, remove, bounds, shade,
    get item() { return item }, get space() { return item && shown?.space },
    get isLoading() { return isLoading }, get isLeaving() { return Boolean(coming && item) } }
}
