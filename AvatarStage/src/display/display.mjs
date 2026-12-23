/** The presentation display. It stands beside the figure and tells it where to look and point. */
import { Box3, MathUtils, Vector3 } from 'three'
import { pictures } from '../pictures.mjs'
import { glassPlate } from './glass.mjs'
import { between, border, onGlass, place, ratioOf } from './layout.mjs'
import { track } from './track.mjs'

const { clamp } = MathUtils

export function display(scene, report, load) {
  const slides = pictures(report, load)
  const plate = glassPlate(), shown = track()
  plate.panel.visible = false
  scene.add(plate.panel)
  let wanted, frame, attention
  const space = new Box3()

  function set(next) {
    wanted = next
    slides.use(next?.source)
  }

  /** The previous slide stays until the next one has loaded. */
  function request(time) {
    const texture = slides.get(wanted?.source)
    if (!wanted) shown.set(undefined, time)
    else if (texture) shown.set({ ...wanted, texture }, time)
  }

  /** The place of a point of the slide in the room. */
  function locate(point, view) {
    const { x, y } = onGlass(point, view)
    return plate.panel.localToWorld(
      new Vector3((clamp(x, 0, 1) - .5) * frame.width, (.5 - clamp(y, 0, 1)) * frame.height, .01))
  }

  function draw(time, mark, aspect, figureHeight) {
    request(time)
    const now = shown.at(time)
    slides.release(shown.uses)
    plate.panel.visible = Boolean(now)
    attention = undefined
    space.makeEmpty()
    if (!now) return
    const target = place(aspect, ratioOf(now.texture), now.side, figureHeight)
    frame = now.outgoing
      ? between(place(aspect, ratioOf(now.outgoing.texture), now.side, figureHeight), target, now.fraction) : target
    plate.place(frame, mark)
    plate.show(now, time)
    plate.panel.updateMatrixWorld()
    const { sign, above } = frame
    attention = { goal: locate(now.goal, now.view), sign, above, strength: now.strength, look: now.look }
    if (shown.side) reserve(frame, mark)
  }

  /** The camera makes room before the glass has unfolded and follows when it changes its shape. */
  function reserve({ center, width, height }, { x, z }) {
    const size = new Vector3(width + 2 * border, height + 2 * border, .2)
    space.setFromCenterAndSize(center.clone().add(new Vector3(x, 0, z)), size)
  }

  return { set, draw, space, settled: slides.settled, get attention() { return attention } }
}
