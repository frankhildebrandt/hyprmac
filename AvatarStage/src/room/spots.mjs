/**
 * Three reusable spotlights. The state decides which of them are lit. The others stay dark, because every
 * other number of lights would need new shaders for everything on the stage.
 */
import { Group, MathUtils, SpotLight } from 'three'
import { pools } from './pools.mjs'
import { shaft } from './shaft.mjs'

const { degToRad } = MathUtils
export const maxSpots = 3

function lamp(parent) {
  const spot = new SpotLight(0xffffff, 0)
  spot.castShadow = true
  spot.shadow.needsUpdate = true
  spot.penumbra = .54
  spot.shadow.mapSize.set(1024, 1024)
  spot.shadow.camera.near = .08
  spot.shadow.camera.far = 150
  spot.shadow.radius = 3.8
  spot.shadow.normalBias = .006
  spot.shadow.bias = -.00007
  parent.add(spot, spot.target)
  const haze = shaft(parent)

  return (cue, seconds) => {
    const isLit = Boolean(cue) && cue.intensity > 0
    spot.shadow.autoUpdate = isLit
    if (isLit) aim(spot, cue)
    else spot.intensity = 0
    haze(spot, isLit && cue.beam > 0 ? cue : undefined, seconds)
    return isLit
  }
}

/** Scale with the throw so that the requested intensity stays the same at the target. */
function aim(spot, { id, x, y, z, targetX, targetY, targetZ, angle, intensity, color }) {
  spot.name = 'Spot_' + id
  spot.position.set(x, y, z)
  spot.target.position.set(targetX, targetY, targetZ)
  spot.color.set(color)
  spot.angle = degToRad(angle / 2)
  spot.intensity = intensity * 8 * Math.max(.25, spot.position.distanceToSquared(spot.target.position))
}

export function spots(scene, tint) {
  const bank = new Group()
  bank.name = 'Spots'
  const floor = pools(bank, tint)
  const lamps = Array.from({ length: maxSpots }, () => lamp(bank))
  scene.add(bank)

  function light(cues, seconds) {
    floor.visible = lamps.map((set, i) => set(cues[i], seconds)).includes(true)
  }
  return { light, bank }
}
