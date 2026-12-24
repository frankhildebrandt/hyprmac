/** The presentation display. It stands beside the figure and tells it where to look and point. */
import { Box3, MathUtils, Vector3 } from 'three'
import { follow } from '../follow.mjs'
import { contents } from './content.mjs'
import { glassPlate } from './glass.mjs'
import { between, border, onGlass, placeAt, ratioOf, stepOf } from './layout.mjs'
import { solids, standing as blocksAt } from './solid.mjs'
import { track } from './track.mjs'

const { clamp } = MathUtils
const leaving = .6

/** Use the figure's walking limits as a hint that scenery may obstruct the projector. */
function beyond(frame, mark, room) {
  if (!room) return 0
  const x = frame.center.x + mark.x, z = frame.center.z + mark.z
  return Number(x < room.minX || x > room.maxX || z < room.minZ || z > room.maxZ)
}

export function display(scene, report, load, createCard) {
  const content = contents(report, load, createCard)
  const plate = glassPlate(), shown = track(), blocks = solids()
  plate.panel.visible = false
  plate.panel.add(blocks.mesh)
  scene.add(plate.panel)
  let requestedAt, frame, attention, grown, presence, suspension, deck, side, foreground, housing
  const progress = follow(0, .9), talking = follow(0, .9)
  const space = new Box3(), base = new Box3()

  /** The previous slide stays until the next one has loaded. */
  function request(time) {
    const slide = content.ready(time)
    if (slide || content.isEmpty) shown.set(slide, requestedAt ?? time)
    requestedAt = undefined
  }

  /** The place of a point of the slide in the room. */
  function locate(point, view) {
    const { x, y } = onGlass(point, view)
    return plate.panel.localToWorld(
      new Vector3((clamp(x, 0, 1) - .5) * frame.width, (.5 - clamp(y, 0, 1)) * frame.height, .01))
  }

  /** A new display opens in its size, an open one grows or shrinks. */
  function grow(size, time) {
    grown ??= follow(stepOf(size), 1.2)
    grown.go(stepOf(size), time)
    return grown.at(time)
  }

  /** Whether the picture has a place for the display. A new one knows that from the beginning. */
  function appear(goal, time) {
    presence ??= follow(goal, leaving)
    presence.go(goal, time)
    return presence.at(time)
  }

  /** The line below the slide shows how far the talk has come. */
  function advance(time) {
    talking.go(deck ? 1 : 0, time)
    if (deck) progress.go(deck.slide / deck.of, time)
    return { progress: progress.at(time), talking: talking.at(time) }
  }

  /** A timer names the seconds that are left. */
  function set(slide, talk, timer, time) {
    requestedAt = time
    if (time !== undefined) shown.prepare(slide, time)
    content.set(slide && timer ? { ...slide, ends: time + timer.remaining } : slide)
    deck = talk
  }

  /**
   * sight is the width that the camera can see in the room. A display above the figure steps out of a cropped
   * picture, because only its lower edge would be left of it. room holds the walking limits of the figure.
   */
  function draw(time, mark, figureHeight, { aspect, sight, isCropped, room, projector }) {
    housing = undefined
    request(time)
    const now = shown.at(time)
    content.draw(time, shown.uses)
    plate.panel.visible = Boolean(now)
    attention = foreground = undefined
    side = now?.side
    space.makeEmpty()
    if (!now) {
      grown = presence = suspension = undefined
      return
    }
    const step = grow(now.size, time)
    const standing = texture => placeAt(step, aspect, ratioOf(texture), now.side, figureHeight, sight)
    const target = standing(now.texture)
    frame = now.outgoing ? between(standing(now.outgoing.texture), target, now.fraction) : target
    const present = appear(isCropped && frame.above ? 0 : 1, time)
    plate.panel.visible = present > 0
    const outside = beyond(frame, mark, room)
    suspension ??= follow(outside, .9)
    suspension.go(outside, time)
    const lift = suspension.at(time)
    const state = {
      ...now, ...advance(time), alpha: now.alpha * present, lamp: now.lamp * present, retire: Math.max(now.retire, 1 - present),
    }
    const { texture, emerged } = blocksAt(now)
    blocks.show(content.blocks(texture), emerged * present, frame)
    function position(source) {
      foreground = present > 0 && (outside || source?.model) ? plate.panel : undefined
      plate.place(frame, mark, lift, source, now.opened)
      plate.show(state, time)
      plate.panel.updateMatrixWorld()
      if (now.takesRoom) reserve(frame, mark)
    }
    if (projector?.model) housing = { projector, reset: () => position() }
    try {
      position(projector)
    } catch (error) {
      recover(error)
    }
    const { sign, above } = frame, { strength, look, facing, turning, turned } = now
    attention = {
      goal: locate(now.goal, now.view), sign, above, turning, turned,
      strength: strength * present, look: look * present, facing: facing * present,
    }
  }

  /** Retry once with the standard device. Only blame the projector if the same frame succeeds. */
  function recover(error, retry) {
    if (!housing) throw error
    const { projector, reset } = housing
    housing = undefined
    reset()
    retry?.()
    projector.fail(error)
  }

  /** A later warm-up reveals hidden parts of the whole scene. Keep the room model out of that draw. */
  function render(work) {
    try {
      work()
    } catch (error) {
      recover(error, work)
    } finally {
      housing?.projector.model.removeFromParent()
    }
  }

  /**
   * The camera makes room before the glass has unfolded, follows when it changes its shape and stays
   * until most of it has dissolved.
   */
  function reserve({ center, width, height }, { x, z }) {
    const size = new Vector3(width + 2 * border, height + 2 * border, .2)
    space.setFromCenterAndSize(center.clone().add(new Vector3(x, 0, z)), size)
    base.setFromObject(plate.device)
  }

  /** The depth of the base must not move the whole slide closer to the camera. */
  const boxes = () => space.isEmpty() ? [] : [
    { id: `display ${side}`, box: space, margin: frame.margin },
    { id: 'display projector', box: base },
  ]

  return {
    set, draw, render, boxes, space, settled: content.settled, postpone: content.postpone,
    get attention() { return attention }, get side() { return side }, get foreground() { return foreground },
    get hasHousing() { return Boolean(housing) },
  }
}
