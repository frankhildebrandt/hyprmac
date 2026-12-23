/** Named framings. Wide windows keep the height, narrow ones step back. */
import { Box3, MathUtils, Vector3 } from 'three'

const { degToRad, lerp, smootherstep } = MathUtils
const fov = 26
const change = 1.1
/** The framings below fit a figure of this height. Others scale them. */
export const usualHeight = 1.5

const full = { center: .76, height: 1.86, width: 1.25, side: 0, above: 5 }

/** Centre height, visible height, least visible width, side angle and elevation. */
export const shots = {
  auto: full,
  full,
  half: { center: 1.06, height: 1.06, width: 1.02, side: 0, above: 3 },
  close: { center: 1.24, height: .68, width: .98, side: 0, above: 1 },
  wide: { center: 1.02, height: 3.1, width: 3.6, side: 0, above: 7 },
  side: { center: .8, height: 1.9, width: 1.25, side: 38, above: 6 },
}

const slope = Math.tan(degToRad(fov / 2))

/** The unit vector from the subject to the camera. */
function direction({ side, above }) {
  const yaw = degToRad(side), pitch = degToRad(above)
  return new Vector3(Math.sin(yaw) * Math.cos(pitch), Math.sin(pitch), Math.cos(yaw) * Math.cos(pitch))
}

/** A framing around the figure alone. */
function portrait({ center, height, width, side, above }, { subject, aspect, figureHeight }) {
  const size = figureHeight / usualHeight
  const distance = .5 * size * Math.max(height, width / aspect) / slope
  return { focus: new Vector3(subject.x, center * size, subject.z), distance, side, above }
}

/** Room for the figure with slightly raised arms. */
export function body({ x, z }, height) {
  const size = height / usualHeight
  return new Box3(new Vector3(x - .42 * size, 0, z - .25 * size), new Vector3(x + .42 * size, height, z + .25 * size))
}

const corners = ({ min, max }) => [min.x, max.x].flatMap(x =>
  [min.y, max.y].flatMap(y => [min.z, max.z].map(z => new Vector3(x, y, z))))

/** Centre and distance along one picture axis so that both outermost points just fit. */
function fit(points, axis, toCamera, tangent) {
  const reach = sign => Math.max(...points.map(p => sign * p.dot(axis) / tangent + p.dot(toCamera)))
  const high = reach(1), low = reach(-1)
  return { center: tangent * (high - low) / 2, distance: (high + low) / 2 }
}

/**
 * The nearest framing that holds the figure and all props, with a margin around them. In front of a
 * photo they stand at the lower edge, where its ground usually is.
 */
function group(shot, { subject, aspect, figureHeight, props, hasPhoto }) {
  const margin = 1.14
  const toCamera = direction(shot)
  const right = new Vector3(0, 1, 0).cross(toCamera).normalize(), up = toCamera.clone().cross(right)
  const points = [body(subject, figureHeight), ...props.map(({ box }) => box)].flatMap(corners)
  const across = fit(points, right, toCamera, slope * aspect / margin)
  const along = fit(points, up, toCamera, slope / margin)
  const distance = Math.max(across.distance, along.distance)
  const height = hasPhoto ? along.center + slope / margin * (distance - along.distance) : along.center
  const focus = right.multiplyScalar(across.center).addScaledVector(up, height)
  return { ...shot, focus, distance }
}

const blend = (a, b, t) => ({
  focus: a.focus.clone().lerp(b.focus, t),
  ...Object.fromEntries(['distance', 'side', 'above'].map(key => [key, lerp(a[key], b[key], t)])),
})

export function framing(camera) {
  camera.fov = fov
  let name = 'full', members = 'false', start = -change, from, shown

  /** Continue from the last picture when the framing, the props or the photo change. */
  function depart(time) {
    from = shown
    start = time
  }

  function set(next, time) {
    if (next === name) return
    name = next
    depart(time)
  }

  function place(subject, time, aspect, figureHeight = usualHeight, props = [], hasPhoto = false) {
    const present = [hasPhoto, ...props.map(({ id }) => id).sort()].join()
    if (name === 'auto' && present !== members) depart(time)
    members = present
    const scene = { subject, aspect, figureHeight, props, hasPhoto }
    const target = name === 'auto' && (hasPhoto || props.length) ? group(shots.auto, scene) : portrait(shots[name], scene)
    shown = from ? blend(from, target, smootherstep(time - start, 0, change)) : target
    camera.position.copy(direction(shown)).multiplyScalar(shown.distance).add(shown.focus)
    camera.aspect = aspect
    camera.near = .05
    camera.far = 120
    camera.lookAt(shown.focus)
    camera.updateProjectionMatrix()
  }
  return { set, place }
}
