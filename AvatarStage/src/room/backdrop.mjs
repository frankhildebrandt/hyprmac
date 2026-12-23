/**
 * The holodeck always stands. A colour, a photo or a movie is a projection in front of it: the last one
 * falls apart, then the next one builds up. Rooms take part as pictures. Another crop of the same photo glides.
 */
import { Color, MathUtils, Matrix4, Mesh, PlaneGeometry, ShaderMaterial, Vector3, Vector4 } from 'three'
import { follow } from '../follow.mjs'
import { fragmentShader, vertexShader } from './scan.mjs'

const { clamp, smootherstep } = MathUtils
/** The backdrop that is the grid itself, and the colour that lamps and shadows find there. */
export const holodeck = 'holodeck'
export const panel = '#06243a'
/** The seconds in which everything falls. If something follows in a short change, it falls in this share of the time. */
export const falling = 1.5
const share = .55
/** Where the wall of the holodeck stands, and the least space it leaves behind a mark. */
const usualZ = -2.5, space = 1.6
/** The seconds in which a room builds up. */
export const rising = 1.5
/** After a room has fallen, the wall takes at least this time to build up. */
const returning = .9
/** A departing photo leaves in this time. */
const farewell = 2.4

/** Focus from the lower left, zoom and aspect ratio. Without a photo the ratio is 0. */
function cropOf(photo) {
  if (!photo) return new Vector4(0, 0, 1, 0)
  const { width, height } = photo.texture.image
  return new Vector4(photo.x, 1 - photo.y, photo.zoom, width / height)
}

/** The surface tells which picture is meant, the key also includes its crop. */
function look({ backdrop, duration }, photo) {
  const crop = cropOf(photo)
  const surface = photo?.source ?? backdrop
  return {
    surface, key: [surface, ...crop.toArray()].join(), crop,
    color: backdrop === holodeck ? panel : backdrop, grid: Number(surface === holodeck),
    texture: photo?.texture ?? null, duration: photo?.duration ?? duration,
  }
}

/** A part of a change. Before it the share is 0, afterwards 1. */
const span = (start, length) => ({ end: start + length, at: time => time < start + length ? clamp((time - start) / length, 0, 1) : 1 })
const over = span(-Infinity, 0)
const quiet = { side: 0, age: -1, strength: 0, colour: '#000000' }

/** capture takes the picture that falls or builds up. It shows the wall, and also a room that leaves or comes. */
export function backdrop(scene, anchor, capture = () => {}) {
  const uniforms = {
    base: { value: new Color() }, level: { value: 1 }, photo: { value: null }, grid: { value: 1 }, crop: { value: cropOf() },
    anchor: { value: anchor ?? new Vector3() }, wallZ: { value: usualZ }, progress: { value: 1 },
    fall: { value: -1 }, picture: { value: null }, live: { value: 0 }, view: { value: new Matrix4() },
    pulse: { value: -1 }, house: { value: 1 }, seconds: { value: 0 },
    ripple: { value: new Vector3(0, -1, 0) }, rippleTint: { value: new Color() },
  }
  const sheet = new Mesh(new PlaneGeometry(2, 2), new ShaderMaterial({
    vertexShader, fragmentShader, uniforms, depthTest: false, depthWrite: false, toneMapped: false,
  }))
  sheet.name = 'Backdrop'
  sheet.renderOrder = -1000
  sheet.frustumCulled = false
  sheet.visible = false
  scene.add(sheet)
  let current = look({ backdrop: holodeck, duration: 0 }), last = current.crop
  const rear = follow(usualZ, 1.2)
  let ruin = over, building = over, glide = over, guest

  /** The wall does not follow the figure. It only moves if the mark of the figure is too far behind. */
  function stand(mark, time) {
    rear.go(Math.min(usualZ, mark.z - space), time)
  }

  function collapse(time, length, room) {
    capture(room)
    ruin = span(time, length)
  }

  /** A room builds up together with the wall. Until then the wall shows its picture. */
  function raise(time, room) {
    const start = Math.max(time, ruin.end)
    building = span(start, Math.max(rising, building.end - start))
    guest = room
  }

  const isRaising = time => Boolean(guest) && time < building.end

  /** The next look waits until everything has fallen. During the fall and next to a new room it is only exchanged. */
  function replace(next, time, leaving) {
    const { duration, grid } = next, isStanding = !current.grid && time >= ruin.end
    glide = over
    current = next
    if (!leaving && isRaising(time)) return
    if (leaving) collapse(time, falling, leaving)
    else if (!duration) ruin = over
    else if (isStanding) collapse(time, Math.min(falling, grid ? duration : share * duration))
    const start = Math.max(time, ruin.end)
    building = grid ? over : span(start, Math.max(leaving ? returning : 0, time + duration - start))
    guest = undefined
  }

  function move(next, time) {
    last = uniforms.crop.value.clone()
    glide = span(time, next.duration)
    current = next
  }

  /** A room that leaves falls together with the wall, even if the wall stays the same. */
  function set(room, time, picture, leaving) {
    const next = look(room, picture)
    if (current.texture && !picture) next.duration = farewell
    if (leaving || next.surface !== current.surface) replace(next, time, leaving)
    else if (next.key !== current.key) move(next, time)
    else current.color = next.color
  }

  /**
   * The sheet carries the light level too, so a dimmed room keeps its look during the change. The pulse is
   * its age or -1. The house light dims the glowing grid. A ripple
   * colours the lines of a standing grid from an upper corner.
   */
  function tick(time, ambient, pulse = -1, house = 1, ripple = quiet) {
    const { base, level, photo, grid, crop, progress, fall, live } = uniforms
    photo.value = current.texture
    grid.value = current.grid
    crop.value.lerpVectors(last, current.crop, smootherstep(glide.at(time), 0, 1))
    progress.value = building.at(time)
    fall.value = time < ruin.end ? ruin.at(time) : -1
    live.value = Number(isRaising(time) && fall.value < 0)
    base.value.set(current.color).multiplyScalar(ambient)
    level.value = ambient
    uniforms.pulse.value = pulse
    uniforms.house.value = house
    uniforms.ripple.value.set(ripple.side, ripple.age, ripple.strength)
    uniforms.rippleTint.value.set(ripple.colour)
    uniforms.seconds.value = time
    uniforms.wallZ.value = rear.at(time)
    sheet.visible = Boolean(photo.value || grid.value) || isChanging() || pulse >= 0
  }

  /** Photograph the room of this moment as it stands in front of its complete wall. */
  function portray() {
    const { progress, live } = uniforms
    if (!live.value) return
    const share = progress.value
    progress.value = 1
    live.value = 0
    guest.visible = true
    capture(guest)
    guest.visible = false
    progress.value = share
    live.value = 1
  }

  const isChanging = () => uniforms.progress.value < 1 || uniforms.fall.value >= 0

  return { set, stand, raise, isRaising, tick, portray, uniforms, uses: texture => texture === current.texture, clearAt: () => ruin.end, mesh: sheet,
    get visible() { return sheet.visible }, get isChanging() { return isChanging() } }
}
