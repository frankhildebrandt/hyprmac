/**
 * The holo wall shows a colour, a photo, a movie or the empty holodeck. A new look builds up behind a grid,
 * another crop of the same photo glides. Requests during a change wait for its end.
 */
import { Color, MathUtils, Mesh, PlaneGeometry, ShaderMaterial, Vector3, Vector4 } from 'three'
import { fragmentShader, gone, vertexShader } from './scan.mjs'

const { clamp, lerp, smootherstep } = MathUtils
/** The backdrop that is the grid itself, and the colour that lamps and shadows find there. */
export const holodeck = 'holodeck'
export const panel = '#06243a'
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

const quiet = { side: 0, age: -1, strength: 0, colour: '#000000' }

export function backdrop(scene, anchor) {
  const uniforms = {
    priorBase: { value: new Color() }, base: { value: new Color() }, level: { value: 1 },
    priorPhoto: { value: null }, photo: { value: null },
    priorGrid: { value: 0 }, grid: { value: 0 },
    priorCrop: { value: cropOf() }, crop: { value: cropOf() },
    anchor: { value: anchor ?? new Vector3() }, progress: { value: 1 }, reveal: { value: 0 },
    pulse: { value: -1 }, house: { value: 1 }, seconds: { value: 0 },
    ripple: { value: new Vector3(0, -1, 0) }, rippleTint: { value: new Color() },
  }
  const { priorBase, base, level, priorPhoto, photo, priorCrop, crop, priorGrid, grid, progress, reveal } = uniforms
  const sheet = new Mesh(new PlaneGeometry(2, 2), new ShaderMaterial({
    vertexShader, fragmentShader, uniforms, depthTest: false, depthWrite: false, toneMapped: false,
  }))
  sheet.name = 'Backdrop'
  sheet.renderOrder = -1000
  sheet.frustumCulled = false
  sheet.visible = false
  scene.add(sheet)
  let current = look({ backdrop: holodeck, duration: 0 }), waiting, start = 0
  grid.value = 1

  function begin(next, time) {
    start = time
    priorBase.value.copy(base.value)
    priorPhoto.value = photo.value
    priorCrop.value.copy(crop.value)
    photo.value = next.texture
    priorGrid.value = grid.value
    grid.value = next.grid
    progress.value = 0
    reveal.value = Number(next.surface !== current.surface)
    current = next
  }

  /** A standing grid needs no dissolve, so the next look builds up at once. */
  function advance(time) {
    const { duration } = current
    const t = duration ? clamp((time - start) / duration, 0, 1) : 1
    progress.value = priorGrid.value && reveal.value ? lerp(gone, 1, t) : t
    if (reveal.value) crop.value.copy(current.crop)
    else crop.value.lerpVectors(priorCrop.value, current.crop, smootherstep(t, 0, 1))
    if (t < 1) return
    priorPhoto.value = null
    if (!waiting) return
    begin(waiting, start + duration)
    waiting = undefined
    advance(time)
  }

  function set(room, time, picture) {
    const next = look(room, picture)
    advance(time)
    if (next.key === (waiting ?? current).key) {
      (waiting ?? current).color = next.color
      return
    }
    if (current.texture && !picture) next.duration = farewell
    if (progress.value < 1 && next.duration) waiting = next.key === current.key ? undefined : next
    else {
      waiting = undefined
      begin(next, time)
    }
  }

  /**
   * The sheet carries the light level too, so a dimmed room keeps its look during the sweep. The pulse is
   * its age or -1. The house light dims the glowing grid. A ripple
   * colours the lines of a standing grid from an upper corner.
   */
  function tick(time, ambient, pulse = -1, house = 1, ripple = quiet) {
    advance(time)
    base.value.set(current.color).multiplyScalar(ambient)
    level.value = ambient
    uniforms.pulse.value = pulse
    uniforms.house.value = house
    uniforms.ripple.value.set(ripple.side, ripple.age, ripple.strength)
    uniforms.rippleTint.value.set(ripple.colour)
    uniforms.seconds.value = time
    sheet.visible = Boolean(photo.value || grid.value) || progress.value < 1 || pulse >= 0
  }

  const uses = texture => [photo.value, priorPhoto.value, waiting?.texture].includes(texture)
  return { set, tick, uses, uniforms, get visible() { return sheet.visible },
    get sweeping() { return progress.value < 1 && reveal.value > 0 } }
}
