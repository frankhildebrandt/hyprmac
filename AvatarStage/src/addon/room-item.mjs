/** Keep an optional projector failure separate from the room and its clock. */
import { Color } from 'three'
import { housing } from './housing.mjs'

function checked(color, target = new Color()) {
  if (color === undefined) return
  if (!(color instanceof Color) || ![color.r, color.g, color.b].every(value => Number.isFinite(value) && value >= 0 && value <= 1)) {
    throw new Error('Expected a THREE.Color with components from 0 to 1')
  }
  return target.copy(color)
}

export function roomItem(item, source, report) {
  let description, projector

  function release() {
    const current = projector
    projector = description = undefined
    current?.dispose?.()
  }

  function fail(error) {
    release()
    report(source, new Error('Projector: ' + (error?.message ?? error)))
  }

  try {
    description = item.projector
    if (description !== undefined) {
      if (description?.constructor !== Object) throw new Error('Expected a projector description')
      const { model, outlet } = description
      const color = checked(description.color)
      const casing = model !== undefined || outlet !== undefined ? housing(item.root, model, outlet) : undefined
      projector = { ...casing, color }
    }
  } catch (error) {
    fail(error)
  }

  function update(calls, time) {
    item.update?.(calls, time)
    if (!projector) return
    try {
      if (item.projector !== description) throw new Error('Keep the same projector description')
      projector.verify?.(description)
      projector.color = checked(description.color, projector.color)
    } catch (error) {
      fail(error)
    }
  }

  return { root: item.root, update, release, failProjector: fail, get projector() { return projector } }
}
