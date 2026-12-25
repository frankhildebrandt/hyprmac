/** Named framings. Wide windows keep the height, narrow ones step back. */
import { Box3, MathUtils, Vector3 } from 'three'
import { depth } from './motion/pastime.mjs'
import { ride } from './ride.mjs'

const { degToRad, lerp, radToDeg, smootherstep } = MathUtils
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

/** Half the visible height at a distance of one metre, for the usual lens and the widest one. */
const slope = Math.tan(degToRad(13)), widest = Math.tan(degToRad(40))

/** The camera looks down a little, so what hangs above the figure is nearer by this. */
const nearer = .35
/** The width above the figure that the widest lens shows at the greatest distance of a room. */
export const sight = (limit, aspect) => 2 * (limit - nearer) * widest * aspect

/** The unit vector from the subject to the camera. */
function direction({ side, above }) {
  const yaw = degToRad(side), pitch = degToRad(above)
  return new Vector3(Math.sin(yaw) * Math.cos(pitch), Math.sin(pitch), Math.cos(yaw) * Math.cos(pitch))
}

/** The directions to the right and up in the picture. */
function axes(toCamera) {
  const right = new Vector3(0, 1, 0).cross(toCamera).normalize()
  return { right, up: toCamera.clone().cross(right) }
}

/** Free space around everyone in the picture. A prop can ask for less. */
const marginOf = props => Math.min(1.14, ...props.map(({ margin = 1.14 }) => margin))

/** A framing around the figure alone. */
function portrait({ center, height, width, side, above }, { subject, aspect, figureHeight }) {
  const size = figureHeight / usualHeight
  const distance = .5 * size * Math.max(height, width / aspect) / slope
  return { focus: new Vector3(subject.x, center * size, subject.z), distance, side, above, slope }
}

/** Room for the figure with slightly raised arms. A wider one tells its own reach to the left and right. */
export function body({ x, z, reach }, height) {
  const size = height / usualHeight, wide = reach ?? .42 * size
  return new Box3(new Vector3(x - wide, 0, z - .25 * size), new Vector3(x + wide, height, z + .25 * size))
}

/** The part of the stage in which a figure without work wanders about. */
export const surroundings = ({ x, z }, width, height) =>
  body({ x: x - width, z: z + depth[0] }, height).union(body({ x: x + width, z: z + depth[1] }, height))

export const corners = ({ min, max }) => [min.x, max.x].flatMap(x =>
  [min.y, max.y].flatMap(y => [min.z, max.z].map(z => new Vector3(x, y, z))))

/** The outermost points of the figure and all props. */
const cornersOf = ({ subject, figureHeight, props }) => [body(subject, figureHeight), ...props.map(({ box }) => box)].flatMap(corners)

/** The left and right end of a box in the picture, from -1 to 1. */
export function across(box, camera) {
  camera.updateMatrixWorld()
  const places = corners(box).map(corner => corner.project(camera).x)
  return [Math.min(...places), Math.max(...places)]
}

/** Centre and distance along one picture axis so that both outermost points just fit. */
function fit(points, axis, toCamera, tangent) {
  const reach = sign => Math.max(...points.map(p => sign * p.dot(axis) / tangent + p.dot(toCamera)))
  const high = reach(1), low = reach(-1)
  return { center: tangent * (high - low) / 2, distance: (high + low) / 2 }
}

/**
 * The nearest framing that holds the figure and all props, with a margin around them. The distance counts from
 * the figure. In front of a photo they stand at the lower edge, where its ground usually is.
 */
function group(shot, scene) {
  const { subject, aspect, props, hasPhoto } = scene, toCamera = direction(shot), { right, up } = axes(toCamera)
  const points = cornersOf(scene), margin = marginOf(props)
  const across = fit(points, right, toCamera, slope * aspect / margin)
  const along = fit(points, up, toCamera, slope / margin)
  const distance = Math.max(across.distance, along.distance)
  const height = hasPhoto ? along.center + slope / margin * (distance - along.distance) : along.center
  const depth = toCamera.dot(new Vector3(subject.x, 0, subject.z))
  const focus = right.multiplyScalar(across.center).addScaledVector(up, height).addScaledVector(toCamera, depth)
  return { ...shot, focus, distance: distance - depth, slope }
}

/** In a small room the camera stays within the limit and uses a wider lens, so that everyone remains visible. */
function inside(view, limit, scene) {
  if (view.distance <= limit) return view
  const toCamera = direction(view), { right, up } = axes(toCamera), margin = marginOf(scene.props)
  const needed = cornersOf(scene).map(corner => {
    const p = corner.sub(view.focus)
    return margin * Math.max(Math.abs(p.dot(right)) / scene.aspect, Math.abs(p.dot(up))) / Math.max(.1, limit - p.dot(toCamera))
  })
  return { ...view, distance: limit, slope: Math.min(widest, Math.max(slope * view.distance / limit, ...needed)) }
}

const blend = (a, b, t) => ({
  focus: a.focus.clone().lerp(b.focus, t),
  ...Object.fromEntries(['distance', 'side', 'above', 'slope'].map(key => [key, lerp(a[key], b[key], t)])),
})

/** How far the picture moves so that a figure alone does not stand behind the covered side. It never leaves the picture. */
function evasion(side, { subject, figureHeight, aspect }, view) {
  const { min, max } = body(subject, figureHeight)
  const half = (max.x - min.x) / 2 / (view.slope * aspect * view.distance), room = Math.max(0, .97 - half)
  return Math.sign(side) * Math.min(room, Math.max(0, half + Math.abs(side) - 1))
}

/** The lower and upper end of the group in the picture, from -1 to 1. */
function heights(view, up, scene) {
  const toCamera = direction(view)
  const all = cornersOf(scene).map(corner => {
    const p = corner.sub(view.focus)
    return p.dot(up) / view.slope / (view.distance - p.dot(toCamera))
  })
  return [Math.min(...all), Math.max(...all)]
}

/** The lowest place for feet in the picture. */
const ground = -.9
/** The least height that is left for a group, where 2 is the whole picture. */
const least = .85

/**
 * Make room for notices: a figure alone steps aside. A group and a narrow picture sink to the lower
 * edge, stay above the words there and only shrink if that is not enough. Before the display becomes too
 * small to read, the feet go behind the words.
 */
function yielding(view, { side, top, bottom }, scene) {
  const { right, up } = axes(direction(view)), focus = view.focus.clone()
  if (!scene.props.length && scene.aspect >= 1) {
    const step = evasion(side, scene, view) * view.slope * scene.aspect * view.distance
    return { ...view, focus: focus.addScaledVector(right, step) }
  }
  const [low, high] = heights(view, up, scene), ceiling = 1 - 2 * top, floor = 2 * bottom - 1
  if ((!top || high <= ceiling) && (!bottom || low >= floor)) return view
  const lowest = Math.max(floor, Math.min(low, ground)), scale = Math.max(1, (high - low) / Math.max(least, ceiling - lowest))
  const slope = Math.min(widest, view.slope * scale), share = view.slope / slope
  const lift = bottom ? Math.max(0, floor - low * share) : 0, drop = -Math.min(lift, ceiling - high * share)
  return { ...view, slope, focus: focus.addScaledVector(up, drop * slope * view.distance) }
}

const uncovered = { side: 0, top: 0, bottom: 0 }

export function framing(camera) {
  let name = 'full', members = 'false', limit = Infinity, start = -change, from, shown
  const glide = ride()

  /** Continue from the last picture when the framing, the props or the photo change. */
  function depart(time) {
    from = shown
    start = time
  }

  /** The limit is the greatest distance that the room allows. */
  function set(next, time, nextLimit = Infinity) {
    if (next === name && nextLimit === limit) return
    name = next
    limit = nextLimit
    depart(time)
  }

  function place(subject, time, aspect, figureHeight = usualHeight, props = [], hasPhoto = false, covered = uncovered) {
    const present = [hasPhoto, ...props.map(({ id }) => id).sort()].join()
    if (name === 'auto' && present !== members) depart(time)
    members = present
    const isGroup = name === 'auto' && (hasPhoto || props.length)
    const scene = { subject, aspect, figureHeight, props: isGroup ? props : [], hasPhoto }
    const shot = isGroup ? group(shots.auto, scene) : portrait(shots[name], scene)
    const aim = glide.along(inside(shot, limit, scene), time, hasPhoto)
    const target = yielding(aim, { ...uncovered, ...covered }, scene)
    const view = from ? blend(from, target, smootherstep(time - start, 0, change)) : target
    shown = view
    camera.position.copy(direction(view)).multiplyScalar(view.distance).add(view.focus)
    camera.fov = 2 * radToDeg(Math.atan(view.slope))
    camera.aspect = aspect
    camera.near = .05
    camera.far = 120
    camera.lookAt(view.focus)
    camera.updateProjectionMatrix()
  }
  return { set, place, ride: glide.go }
}
