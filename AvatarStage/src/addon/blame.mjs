/**
 * An add-on can also break the drawing itself, for example without a material. The item without which it
 * works again stays hidden and is reported. Without a culprit the error remains.
 */
export function blame(places, draw, error) {
  for (const place of places) {
    if (!place.item) continue
    place.item.root.visible = false
    try {
      draw()
    } catch {
      place.item.root.visible = true
      continue
    }
    return place.fail(error)
  }
  throw error
}
