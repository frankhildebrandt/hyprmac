/** One place for an exchangeable item. A failing add-on is reported and never stops the stage. */
import { castOnFloor } from '../room/shadow.mjs'

export function holder({ create, parent, report, initial }) {
  let wanted, item = initial, failed = false
  show(initial)

  function show(next) {
    item?.root.removeFromParent()
    item = next
    failed = false
    if (!item) return
    castOnFloor(item.root)
    parent.add(item.root)
  }

  async function use(source) {
    if (source === wanted) return
    wanted = source
    try {
      const next = source ? await create(source) : initial
      if (source === wanted) show(next)
    } catch (error) {
      report(source, error)
    }
  }

  /** After an error the item keeps its last look. */
  function update(input, time) {
    if (failed || !item?.update) return
    try {
      item.update(input, time)
    } catch (error) {
      failed = true
      report(wanted, error)
    }
  }
  return { use, update, get item() { return item } }
}
