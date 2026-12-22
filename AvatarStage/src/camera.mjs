/** Named framings around the presenter. Wide windows keep the height, narrow ones step back. */
import { MathUtils, Vector3 } from 'three'

const { degToRad, lerp, smootherstep } = MathUtils
const fov = 26
const change = 1.1
/** The framings below fit a figure of this height. Others scale them. */
export const usualHeight = 1.5

/** Centre height, visible height, least visible width, side angle and elevation. */
export const shots = {
  full: { center: .76, height: 1.86, width: 1.25, side: 0, above: 5 },
  half: { center: 1.06, height: 1.06, width: 1.02, side: 0, above: 3 },
  close: { center: 1.24, height: .68, width: .98, side: 0, above: 1 },
  wide: { center: 1.02, height: 3.1, width: 3.6, side: 0, above: 7 },
  side: { center: .8, height: 1.9, width: 1.25, side: 38, above: 6 },
}

const blendShot = (a, b, t) =>
  Object.fromEntries(Object.keys(b).map(key => [key, lerp(a[key], b[key], t)]))

export function framing(camera) {
  camera.fov = fov
  let from = shots.full, target = shots.full, name = 'full', start = -change
  const focus = new Vector3()
  const shown = time => blendShot(from, target, smootherstep(time - start, 0, change))

  function set(next, time) {
    if (next === name) return
    from = shown(time)
    target = shots[next]
    name = next
    start = time
  }

  function place(subject, time, aspect, figureHeight = usualHeight) {
    const { center, height, width, side, above } = shown(time)
    const size = figureHeight / usualHeight
    const distance = .5 * size * Math.max(height, width / aspect) / Math.tan(degToRad(fov / 2))
    const yaw = degToRad(side), pitch = degToRad(above)
    focus.set(subject.x, center * size, subject.z)
    camera.position.set(Math.sin(yaw) * Math.cos(pitch), Math.sin(pitch), Math.cos(yaw) * Math.cos(pitch))
      .multiplyScalar(distance).add(focus)
    camera.aspect = aspect
    camera.near = .05
    camera.far = 120
    camera.lookAt(focus)
    camera.updateProjectionMatrix()
  }
  return { set, place }
}
