/**
 * The holo wall shows a colour or a photo. A new one builds up behind a temporary grid, another
 * crop of the same photo glides. Requests during a change wait for its end.
 */
import { Color, MathUtils, Mesh, PlaneGeometry, ShaderMaterial, Vector3, Vector4 } from 'three'
import { fragmentShader, vertexShader } from './scan.mjs'

const { clamp, smootherstep } = MathUtils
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
    surface, key: [surface, ...crop.toArray()].join(), color: backdrop, crop,
    texture: photo?.texture ?? null, duration: photo?.duration ?? duration,
  }
}

export function backdrop(scene, anchor) {
  const uniforms = {
    priorBase: { value: new Color() }, base: { value: new Color() }, level: { value: 1 },
    priorPhoto: { value: null }, photo: { value: null },
    priorCrop: { value: cropOf() }, crop: { value: cropOf() },
    anchor: { value: anchor ?? new Vector3() }, progress: { value: 1 }, reveal: { value: 0 },
  }
  const { priorBase, base, level, priorPhoto, photo, priorCrop, crop, progress, reveal } = uniforms
  const sheet = new Mesh(new PlaneGeometry(2, 2), new ShaderMaterial({
    vertexShader, fragmentShader, uniforms, depthTest: false, depthWrite: false, toneMapped: false,
  }))
  sheet.name = 'Backdrop'
  sheet.renderOrder = -1000
  sheet.frustumCulled = false
  sheet.visible = false
  scene.add(sheet)
  let current = look({ backdrop: '#ffffff', duration: 0 }), waiting, start = 0

  function begin(next, time) {
    start = time
    priorBase.value.copy(base.value)
    priorPhoto.value = photo.value
    priorCrop.value.copy(crop.value)
    photo.value = next.texture
    progress.value = 0
    reveal.value = Number(next.surface !== current.surface)
    current = next
  }

  function advance(time) {
    const { duration } = current
    const t = duration ? clamp((time - start) / duration, 0, 1) : 1
    progress.value = t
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

  /** The sheet carries the light level too, so a dimmed room keeps its look during the sweep. */
  function tick(time, ambient) {
    advance(time)
    base.value.set(current.color).multiplyScalar(ambient)
    level.value = ambient
    sheet.visible = Boolean(photo.value) || progress.value < 1
  }

  const uses = texture => [photo.value, priorPhoto.value, waiting?.texture].includes(texture)
  return { set, tick, uses, uniforms, get sweeping() { return progress.value < 1 && reveal.value > 0 } }
}
