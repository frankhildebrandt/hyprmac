/** A small softbox rig for indoor sets. The environment is shared by this renderer only. */
import { DirectionalLight, HemisphereLight, PMREMGenerator } from 'three'
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js'

const maps = new WeakMap()

export function softboxes(scene, renderer, { fill, exposure, key, edge }) {
  if (!maps.has(renderer)) {
    const room = new RoomEnvironment()
    const env = new PMREMGenerator(renderer)
    maps.set(renderer, env.fromScene(room, .04))
    room.dispose()
    env.dispose()
  }
  scene.environment = maps.get(renderer).texture
  scene.environmentIntensity = exposure
  const front = new DirectionalLight(key, 2.26)
  front.position.set(-3.3, 5, 4)
  const rim = new DirectionalLight(edge, 2.5)
  rim.position.set(3.2, 4, -4.4)
  scene.add(front, rim, new HemisphereLight(fill, 0x445462, .7))
  return { front, rim }
}
