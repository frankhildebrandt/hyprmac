/** Keep an optional projector failure separate from the room and its clock. */
import { Color } from 'three'

function checked(color, target = new Color()) {
  if (color === undefined) return
  if (!(color instanceof Color) || ![color.r, color.g, color.b].every(value => Number.isFinite(value) && value >= 0 && value <= 1)) {
    throw new Error('Expected a THREE.Color with components from 0 to 1')
  }
  return target.copy(color)
}

export function roomItem(item, source, report) {
  let description, projector

  function fail(error) {
    projector = undefined
    report(source, new Error('Projector: ' + (error?.message ?? error)))
  }

  try {
    description = item.projector
    if (description !== undefined) projector = { color: checked(description.color) }
  } catch (error) {
    fail(error)
  }

  function update(calls, time) {
    item.update?.(calls, time)
    if (!projector) return
    try {
      if (item.projector !== description) throw new Error('Keep the same projector description')
      projector.color = checked(description.color, projector.color)
    } catch (error) {
      fail(error)
    }
  }

  return { root: item.root, update, get projector() { return projector } }
}
