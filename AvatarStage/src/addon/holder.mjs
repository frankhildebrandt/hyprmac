/**
 * One place for an exchangeable item and the calls of its functions. A failing add-on is reported
 * and never stops the stage.
 */
import { Box3 } from 'three'
import { castOnFloor } from '../room/shadow.mjs'
import { callClock } from './calls.mjs'

export function holder({ create, parent, report, initial }) {
  let wanted, shown, item = initial, failed = false
  const bounds = new Box3(), shade = new Box3()
  show(initial)

  function show(next) {
    item?.root.removeFromParent()
    item = next
    shown = wanted
    failed = false
    bounds.makeEmpty()
    shade.makeEmpty()
    if (!item) return
    bounds.setFromObject(item.root)
    shade.copy(castOnFloor(item.root))
    parent.add(item.root)
  }

  async function load(source) {
    try {
      const next = source ? await create(source) : initial
      if (source === wanted.source) show(next)
    } catch (error) {
      report(source, error)
    }
  }

  /** Versions of the same add-on share their calls. The shown item keeps its own until the next has loaded. */
  function set({ addon, source, calls = {} }, time) {
    const last = wanted
    const clock = last?.addon === addon ? last.clock : callClock()
    clock.set(calls, time)
    wanted = { addon, source, calls, clock }
    if (shown?.source === source) shown = wanted
    if (last?.source !== source) return load(source)
  }

  const calls = time => shown ? shown.clock.at(shown.calls, time) : {}

  /** After an error the item keeps its last look. */
  function update(input, time) {
    if (failed || !item?.update) return
    try {
      item.update(input, time)
    } catch (error) {
      failed = true
      report(shown.source, error)
    }
  }
  return { set, calls, update, bounds, shade, get item() { return item } }
}
