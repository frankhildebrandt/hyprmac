/** Seamless white stage. State changes run on the clock that the caller passes in. */
import { Color, DirectionalLight, MathUtils, Scene } from 'three'
import { backdrop } from './backdrop.mjs'
import { floorShadow } from './shadow.mjs'
import { softboxes } from './softbox.mjs'
import { spots } from './spots.mjs'
import { blendRoom } from './transition.mjs'

export const blank = { ambient: 1, backdrop: '#ffffff', spots: [], duration: 0 }

export function room(renderer, camera, root) {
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
  const shadow = floorShadow(scene, renderer, root, front)
  const light = spots(scene, tint)
  const wall = backdrop(scene, root.position)
  let from = blank, target = blank, shown = blank, start = 0

  function set(next, time) {
    from = shown
    target = next
    start = time
    wall.set(next, time)
  }

  function draw(time) {
    const progress = target.duration ? MathUtils.clamp((time - start) / target.duration, 0, 1) : 1
    shown = blendRoom(from, target, progress)
    wall.tick(time, shown.ambient)
    tint.set(shown.backdrop).multiplyScalar(shown.ambient)
    scene.environmentIntensity = exposure * shown.ambient
    for (const [lamp, intensity] of house) lamp.intensity = intensity * shown.ambient
    shadow.backdrop.copy(tint)
    light(shown.spots, time)
    shadow.cast(.45)
    renderer.render(scene, camera)
  }

  return { scene, set, draw }
}
