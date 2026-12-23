/** A sheet of light that sweeps through the room. It takes the last room along and builds up the next one. */
import { Box3, BoxGeometry, Group, MathUtils, Mesh, Plane, ShaderMaterial, Vector3 } from 'three'
import { castsOnFloor, touchFloor } from '../room/shadow.mjs'

const { clamp, lerp, smoothstep } = MathUtils
const closing = .9, opening = 1.5
/** The sweep stays where the camera looks. Whatever lies beyond changes at its start or end. */
const reach = 5, tallest = 5, thickness = .035
/** A plane so far away that it hides nothing. */
const nowhere = 1e4

const vertexShader = `
  varying vec3 spot;
  void main() {
    spot = (modelMatrix * vec4(position, 1.)).xyz;
    gl_Position = projectionMatrix * viewMatrix * vec4(spot, 1.);
  }`

/** The grid of the holodeck in the air, brightest where it touches the floor. */
const fragmentShader = `
  varying vec3 spot;
  uniform float strength, height;
  float line(float value) {
    float away = abs(fract(value * 2. + .5) - .5);
    return 1. - smoothstep(.02, .02 + 1.5 * fwidth(value * 2.), away);
  }
  void main() {
    float grid = max(line(spot.y), line(spot.z));
    float foot = exp(-spot.y * 9.);
    float light = strength * (.1 + .4 * grid + .7 * foot) * (1. - .6 * spot.y / height);
    gl_FragColor = vec4(mix(vec3(.12,.78,1.), vec3(.8,.98,1.), foot), 1.);
    #include <colorspace_fragment>
    gl_FragColor = vec4(gl_FragColor.rgb * light, light * .55);
  }`

function sheetOf() {
  const mesh = new Mesh(new BoxGeometry(1, 1, 1).translate(0, .5, 0), new ShaderMaterial({
    uniforms: { strength: { value: 0 }, height: { value: 1 } }, vertexShader, fragmentShader,
    transparent: true, premultipliedAlpha: true, depthWrite: false, toneMapped: false,
  }))
  mesh.name = 'Curtain'
  mesh.renderOrder = 3
  mesh.visible = false
  return mesh
}

/** What it uncovers stands in body. The renderer has to allow clipping planes of materials. */
export function curtain(parent) {
  const body = new Group(), sheet = sheetOf(), size = new Vector3(), middle = new Vector3()
  const cut = new Plane(new Vector3(-1, 0, 0), nowhere)
  parent.add(body, sheet)
  let start = -Infinity, isLeaving = false, casters = [], path = { from: -1, to: 1, side: -1, length: opening }

  const progressAt = time => clamp((time - start) / path.length, 0, 1)
  /** Where the sheet is between the left and the right end, from -1 to 1. */
  const placeAt = time => lerp(path.from, path.to, smoothstep(progressAt(time), 0, 1))

  /** Every material of the room ends at the sheet. */
  function hang() {
    casters = []
    body.updateWorldMatrix(true, true)
    body.traverse(part => {
      for (const each of [part.material ?? []].flat()) Object.assign(each, { clippingPlanes: [cut], clipShadows: true })
      if (part.isMesh && castsOnFloor(part)) casters.push({ part, middle: new Box3().setFromObject(part).getCenter(new Vector3()) })
    })
  }

  /** A room that is still building up goes back the way it came. */
  function leave(time) {
    if (isLeaving) return
    const from = placeAt(time)
    path = from < 1 ? { from, to: -1, side: -1, length: Math.max(.01, closing * (from + 1) / 2) }
      : { from: -1, to: 1, side: 1, length: closing }
    isLeaving = true
    start = time
    hang()
  }

  /** The next room follows as soon as the last one has gone, even if nobody has drawn that moment. */
  function arrive(time) {
    start = isLeaving ? start + path.length : time
    path = { from: -1, to: 1, side: -1, length: opening }
    isLeaving = false
    hang()
  }

  const isClosed = time => isLeaving && time >= start + path.length

  /** Draw the moment in a room with these bounds. */
  function draw(time, bounds) {
    const progress = progressAt(time)
    sheet.visible = progress > 0 && progress < 1 && !bounds.isEmpty()
    bounds.getSize(size)
    bounds.getCenter(middle)
    const edge = Math.min(reach, size.x / 2) * placeAt(time)
    cut.normal.x = path.side
    cut.constant = progress === 1 && !isLeaving ? nowhere : -cut.normal.x * (middle.x + edge)
    for (const { part, middle } of casters) touchFloor(part, cut.distanceToPoint(middle) >= 0)
    if (!sheet.visible) return
    const height = Math.min(size.y, tallest)
    sheet.position.set(middle.x + edge, 0, middle.z)
    sheet.scale.set(thickness, height, size.z)
    sheet.material.uniforms.height.value = height
    sheet.material.uniforms.strength.value = smoothstep(progress, 0, .12) * (1 - smoothstep(progress, .88, 1))
  }
  return { body, sheet, leave, arrive, isClosed, draw }
}
