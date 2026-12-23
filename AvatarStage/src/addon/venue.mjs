/**
 * The place of a room. While it comes and goes, only its picture shows on the wall, so that every material
 * can take part. The wall tells when the last surroundings have fallen.
 */
import { Group } from 'three'

export function venue(parent, wall) {
  const body = new Group()
  body.name = 'Venue'
  parent.add(body)
  let isLeaving = false

  function leave() {
    isLeaving = true
  }

  /** The next room follows as soon as the last one has fallen, even if nobody has drawn that moment. Without one the holodeck remains. */
  function arrive(time) {
    if (body.children.length) wall.raise(isLeaving ? wall.clearAt() : time, body)
    isLeaving = false
  }

  const isClosed = time => isLeaving && time >= wall.clearAt()

  /** An add-on may give a fog to its parent. It covers everything on the stage as long as the room stands there. */
  function draw(time) {
    body.visible = !isLeaving && !wall.isRaising(time)
    parent.fog = body.visible && body.fog || null
  }
  return { body, leave, arrive, isClosed, draw, get isLeaving() { return isLeaving } }
}
