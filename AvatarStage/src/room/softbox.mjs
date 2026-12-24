/** The house lights of the stage and the soft surroundings that shine on everything in it. Returns the front light. */
import { DirectionalLight, HemisphereLight, PMREMGenerator } from 'three'
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js'

export function softboxes(scene, renderer) {
  const room = new RoomEnvironment(), generator = new PMREMGenerator(renderer)
  scene.environment = generator.fromScene(room, .04).texture
  scene.environmentIntensity = .4
  room.dispose()
  generator.dispose()
  const front = new DirectionalLight(0xfffcf8, 2.3), rim = new DirectionalLight(0xbbe8ff, 2.5)
  front.position.set(-3.3, 6.4, 4)
  rim.position.set(3.2, 4, -4.4)
  scene.add(front, rim, new HemisphereLight(0xf0f6ff, 0x445462, .7))
  return front
}
