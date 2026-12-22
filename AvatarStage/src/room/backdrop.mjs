/** Change the backdrop behind a temporary grid. Requests during a sweep wait for its end. */
import { Color, MathUtils, Mesh, PlaneGeometry, ShaderMaterial, Vector3 } from 'three'
import { fragmentShader, vertexShader } from './scan.mjs'

export function backdrop(scene, anchor) {
  const uniforms = {
    priorBase: { value: new Color() }, base: { value: new Color() },
    anchor: { value: anchor ?? new Vector3() }, progress: { value: 1 },
  }
  const sheet = new Mesh(new PlaneGeometry(2, 2), new ShaderMaterial({
    vertexShader, fragmentShader, uniforms, depthTest: false, depthWrite: false, toneMapped: false,
  }))
  sheet.name = 'Backdrop'
  sheet.renderOrder = -1000
  sheet.frustumCulled = false
  sheet.visible = false
  scene.add(sheet)
  let current = '#ffffff', waiting, start = 0, duration = 0

  function begin(next, time) {
    start = time
    duration = next.duration
    uniforms.priorBase.value.copy(uniforms.base.value)
    current = next.backdrop
    sheet.visible = duration > 0
  }

  function set({ backdrop, duration }, time) {
    if (backdrop === (waiting?.backdrop ?? current)) return
    if (sheet.visible && duration) waiting = backdrop === current ? undefined : { backdrop, duration }
    else {
      waiting = undefined
      begin({ backdrop, duration }, time)
    }
  }

  /** The sheet carries the light level too, so a dimmed room keeps its colour during the sweep. */
  function tick(time, ambient) {
    uniforms.base.value.set(current).multiplyScalar(ambient)
    if (!sheet.visible) return
    uniforms.progress.value = MathUtils.clamp((time - start) / duration, 0, 1)
    if (uniforms.progress.value < 1) return
    sheet.visible = false
    if (!waiting) return
    begin(waiting, start + duration)
    waiting = undefined
    tick(time, ambient)
  }

  return { set, tick, uniforms, get sweeping() { return sheet.visible } }
}
