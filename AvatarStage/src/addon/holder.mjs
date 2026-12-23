/** One place for an exchangeable item. A failing add-on is reported and never stops the stage. */
import { Box3 } from 'three'
import { castOnFloor } from '../room/shadow.mjs'

export function holder({ create, parent, report, initial }) {
  let wanted, item = initial, failed = false
  const bounds = new Box3(), shade = new Box3()
  show(initial)

  function show(next) {
    item?.root.removeFromParent()
    item = next
    failed = false
    bounds.makeEmpty()
    shade.makeEmpty()
    if (!item) return
    bounds.setFromObject(item.root)
    shade.copy(castOnFloor(item.root))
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
  return { use, update, bounds, shade, get item() { return item } }
}
