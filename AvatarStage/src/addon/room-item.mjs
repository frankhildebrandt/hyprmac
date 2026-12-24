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

  function release(error) {
    const current = projector
    projector = description = undefined
    const cleanup = current?.dispose?.()
    const failure = error ?? cleanup
    if (failure) report(source, new Error('Projector: ' + (failure.message ?? failure)))
  }

  try {
    description = item.projector
    if (description !== undefined) {
      if (description?.constructor !== Object) throw new Error('Expected a projector description')
      const { model, outlet } = description
      const color = checked(description.color)
      const casing = model !== undefined || outlet !== undefined ? housing(item.root, model, outlet) : undefined
      projector = { ...casing, color, fail: release }
    }
  } catch (error) {
    release(error)
  }

  /** The host stores one message per source. Preserve both causes if one update breaks both. */
  function update(calls, time) {
    let failure
    try {
      item.update?.(calls, time)
    } catch (error) {
      failure = { error }
    }
    if (projector) refresh(failure)
    if (failure) throw failure.error
  }

  function refresh(failure) {
    try {
      if (item.projector !== description) throw new Error('Keep the same projector description')
      projector.verify?.(description)
      projector.color = checked(description.color, projector.color)
    } catch (error) {
      if (failure) {
        release()
        throw new Error(`Projector: ${error?.message ?? error}. Room update: ${failure.error?.message ?? failure.error}`)
      }
      release(error)
    }
  }

  return { root: item.root, update, release, get projector() { return projector } }
}
