/** Seamless white stage. State changes run on the clock that the caller passes in. */
import { Color, DirectionalLight, Group, Scene } from 'three'
import { backdrop, holodeck, panel } from './backdrop.mjs'
import { pictures } from '../pictures.mjs'
import { uploading } from '../texture.mjs'
import { floorShadow } from './shadow.mjs'
import { photographer, present } from './shot.mjs'
import { softboxes } from './softbox.mjs'
import { spots } from './spots.mjs'
import { change as blend } from './transition.mjs'

/** The stage wakes up in the empty holodeck. */
const blank = { ambient: 1, backdrop: panel, spots: [], duration: 0 }
const sun = .45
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
  const actors = new Group().add(root), presentation = new Group(), particles = new Group()
  presentation.add(particles)
  scene.add(actors, presentation, fill)
  const house = scene.children.filter(light => light.isLight).map(light => [light, light.intensity])
  const exposure = scene.environmentIntensity
  const shadow = floorShadow(scene, renderer, front)
  const lamps = spots(scene, tint)
  const photograph = photographer(renderer, scene, camera)
  /** The picture also holds the soft shadows of the room. */
  const wall = backdrop(scene, root.position, room =>
    photograph([wall.mesh, shadow.floor], wall.uniforms, () => shadow.cast(sun, shades), room))
  const photos = pictures(report, uploading(renderer))
  const mood = blend(blank)
  let shown = blank, lit = blank, shades = [], photo
  let wanted = { ...blank, backdrop: holodeck }

  function set(next, picture) {
    wanted = next
    photo = picture
    photos.use(photo?.source)
  }

  /**
   * Begin what was requested. The last look stays until the photo has loaded, a movie runs in a loop. A room
   * that leaves falls together with the wall. Comes before the room changes.
   */
  function change(time, leaving) {
    mood.set(paintable(wanted), time)
    const texture = photos.get(photo?.source)
    if (!photo || texture) wall.set(wanted, time, photo && { ...photo, texture }, leaving)
    else if (leaving) wall.set({ ...wanted, backdrop: holodeck }, time, undefined, leaving)
  }

  function dress(time, { pulse, ripple }) {
    photos.play(time, true)
    wall.tick(time, lit.ambient, pulse, shown.ambient ? lit.ambient / shown.ambient : 1, ripple)
    photos.release(wall.uses)
  }

  /** The boxes hold everything that casts a soft shadow on the floor. A show may change the light and send waves. */
  function draw(time, boxes, show = {}) {
    shown = mood.at(time)
    lit = show.light ? show.light(shown) : shown
    dress(time, show)
    tint.set(lit.backdrop).multiplyScalar(lit.ambient)
    scene.environmentIntensity = exposure * lit.ambient
    for (const [lamp, intensity] of house) lamp.intensity = intensity * lit.ambient
    shadow.backdrop.copy(tint)
    lamps.light(lit.spots, time)
    shades = boxes
    wall.portray()
    shadow.cast(sun, shades)
    const { display, venue } = show
    const separate = display && venue?.visible
    const particleDepth = separate && particles.children.length && { room: venue, display }
    present(renderer, scene, camera, actors, separate && presentation, particleDepth, show.litDisplay)
  }

  return { scene, actors, presentation, particles, wall, set, change, draw, settled: photos.settled, postpone: photos.postpone }
}
