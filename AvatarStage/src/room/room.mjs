/** Seamless white stage. State changes run on the clock that the caller passes in. */
import { Color, DirectionalLight, MathUtils, Scene } from 'three'
import { backdrop, holodeck, panel } from './backdrop.mjs'
import { pictures } from '../pictures.mjs'
import { floorShadow } from './shadow.mjs'
import { softboxes } from './softbox.mjs'
import { spots } from './spots.mjs'
import { blendRoom } from './transition.mjs'

/** The stage wakes up in the empty holodeck. */
const blank = { ambient: 1, backdrop: panel, spots: [], duration: 0 }
const paintable = room => room.backdrop === holodeck ? { ...room, backdrop: panel } : room

export function room(renderer, camera, root, report) {
  const scene = new Scene()
  const tint = new Color()
  scene.background = tint
  const { front } = softboxes(scene, renderer, { key: 0xfffcf8, fill: 0xf0f6ff, edge: 0xbbe8ff, exposure: .4 })
  front.position.y = 6.4
  front.intensity = 2.3
  const fill = new DirectionalLight(0xffffff, .28)
  fill.position.set(-1.6, 6, 2.8)
  scene.add(root, fill)
  const house = scene.children.filter(light => light.isLight).map(light => [light, light.intensity])
  const exposure = scene.environmentIntensity
  const shadow = floorShadow(scene, renderer, front)
  const light = spots(scene, tint)
  const wall = backdrop(scene, root.position)
  const photos = pictures(report)
  let from = blank, target = blank, shown = blank, lit = blank, start = 0, photo
  let look = { ...blank, backdrop: holodeck }

  function set(next, picture, time) {
    from = shown
    target = paintable(next)
    look = next
    start = time
    photo = picture
    photos.use(photo?.source)
  }

  /** The previous look stays until the requested photo has loaded. A movie runs in a loop. */
  function dress(time, { pulse, ripple }) {
    const texture = photos.get(photo?.source)
    if (!photo) wall.set(look, time)
    else if (texture) wall.set(look, time, { ...photo, texture })
    photos.play(time, true)
    wall.tick(time, lit.ambient, pulse, shown.ambient ? lit.ambient / shown.ambient : 1, ripple)
    photos.release(wall.uses)
  }

  /** The boxes hold everything that casts a soft shadow on the floor. A show may change the light and send waves. */
  function draw(time, boxes, show = {}) {
    const progress = target.duration ? MathUtils.clamp((time - start) / target.duration, 0, 1) : 1
    shown = blendRoom(from, target, progress)
    lit = show.light ? show.light(shown) : shown
    dress(time, show)
    tint.set(lit.backdrop).multiplyScalar(lit.ambient)
    scene.environmentIntensity = exposure * lit.ambient
    for (const [lamp, intensity] of house) lamp.intensity = intensity * lit.ambient
    shadow.backdrop.copy(tint)
    light(lit.spots, time)
    shadow.cast(.45, boxes)
    renderer.render(scene, camera)
  }

  return { scene, set, draw, settled: photos.settled }
}
