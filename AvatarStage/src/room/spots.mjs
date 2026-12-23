/** Three reusable spotlights. The state decides which of them are lit. */
import { Group, MathUtils, SpotLight } from 'three'
import { pools } from './pools.mjs'
import { shaft } from './shaft.mjs'

const { degToRad } = MathUtils
export const maxSpots = 3

function lamp(parent) {
  const spot = new SpotLight(0xffffff, 0)
  spot.visible = false
  spot.castShadow = true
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
    spot.visible = Boolean(cue) && cue.intensity > 0
    if (spot.visible) aim(spot, cue)
    haze(spot, cue, seconds)
    return spot.visible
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
  pools(bank, tint)
  const lamps = Array.from({ length: maxSpots }, () => lamp(bank))
  scene.add(bank)

  function light(cues, seconds) {
    const lit = lamps.map((set, i) => set(cues[i], seconds))
    bank.visible = lit.includes(true)
  }

  /** Draw with this many lamps, then return to the lamps of before. */
  const rehearsal = lit => draw => {
    const beams = bank.children.filter(part => part.isLight), last = [bank, ...beams].map(part => part.visible)
    bank.visible = lit > 0
    beams.forEach((beam, i) => { beam.visible = i < lit })
    try {
      draw()
    } finally {
      ;[bank, ...beams].forEach((part, i) => { part.visible = last[i] })
    }
  }
  return { light, rehearsals: Array.from({ length: maxSpots + 1 }, (_, lit) => rehearsal(lit)) }
}
