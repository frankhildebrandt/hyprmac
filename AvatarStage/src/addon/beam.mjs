/** A column of light. Whoever leaves narrows to a line in it, and the next one opens out of it. */
import { CylinderGeometry, DoubleSide, Group, MathUtils, Mesh, ShaderMaterial, Vector3 } from 'three'

const { clamp, lerp, smootherstep, smoothstep } = MathUtils
const closing = .32, opening = .55, fading = .3, thin = .006

const vertexShader = `
  varying float level, facing;
  varying vec2 place;
  void main() {
    vec4 eye = modelViewMatrix * vec4(position, 1.);
    vec3 side = normalize(normalMatrix * normal);
    facing = abs(dot(side, normalize(-eye.xyz)));
    level = uv.y;
    place = vec2(uv.x, uv.y);
    gl_Position = projectionMatrix * eye;
  }`

/** Brightest in the middle, with streaks that run upwards. It also stays visible in front of a white wall. */
const fragmentShader = `
  varying float level, facing;
  varying vec2 place;
  uniform float strength, seconds;
  void main() {
    float streak = pow(.5 + .5 * sin(place.x * 188. + sin(level * 9. - seconds * 7.) * 2.), 5.);
    float ends = smoothstep(0., .05, level) * (1. - smoothstep(.55, 1., level));
    float light = strength * ends * (pow(facing, 3.) * .8 + .5 * streak * facing);
    gl_FragColor = vec4(mix(vec3(.12,.78,1.), vec3(.8,.98,1.), pow(facing, 6.)), 1.);
    #include <colorspace_fragment>
    gl_FragColor = vec4(gl_FragColor.rgb * light, light * .55);
  }`

function columnOf() {
  const material = new ShaderMaterial({
    uniforms: { strength: { value: 0 }, seconds: { value: 0 } }, vertexShader, fragmentShader, side: DoubleSide,
    transparent: true, premultipliedAlpha: true, depthWrite: false, toneMapped: false,
  })
  const mesh = new Mesh(new CylinderGeometry(1, 1, 1, 40, 1, true).translate(0, .5, 0), material)
  mesh.name = 'Beam'
  mesh.renderOrder = 3
  mesh.visible = false
  return mesh
}

/** Items go into body. The light rises for wait seconds before the item opens out of it, because the camera may need a moment to see something new. */
export function beam(parent, wait = 0) {
  const body = new Group(), column = columnOf(), size = new Vector3(), middle = new Vector3()
  parent.add(body, column)
  let start = -Infinity, isLeaving = false, widest = 1

  /** How far the item is open while it arrives. */
  const opened = time => smootherstep(time - start, .08, opening)

  /** Closes from its present width, so that nothing jumps up that nobody has seen. */
  function leave(time) {
    if (isLeaving) return
    widest = opened(time)
    isLeaving = true
    start = time
  }

  /** The next one opens as soon as the last one has closed, even if nobody has drawn that moment. */
  function arrive(time) {
    start = isLeaving ? start + closing : time + wait
    isLeaving = false
  }

  const isClosed = time => isLeaving && time >= start + closing
  const isOver = time => isLeaving && time >= start + closing + fading

  /** Draw the moment around an item with these bounds. */
  function draw(time, bounds) {
    const age = time - start
    const width = isLeaving ? widest * (1 - smoothstep(age, 0, closing)) : opened(time)
    const strength = isLeaving ? Number(widest > 0) * smoothstep(age, 0, .2) * (1 - smoothstep(age, closing, closing + fading))
      : smoothstep(age, -wait, 0) * (1 - smoothstep(age, .2, opening + .15))
    body.scale.set(Math.max(thin, width), lerp(1.08, 1, width), Math.max(thin, width))
    body.visible = isLeaving ? widest > 0 && age < closing : age >= 0
    column.visible = strength > 0 && !bounds.isEmpty()
    if (!column.visible) return
    bounds.getSize(size)
    bounds.getCenter(middle)
    const radius = clamp(Math.max(size.x, size.z) * .5, .12, 1.6) * lerp(.35, 1.05, width)
    column.position.set(middle.x, bounds.min.y, middle.z)
    column.scale.set(radius, size.y * 1.35, radius)
    column.material.uniforms.strength.value = strength
    column.material.uniforms.seconds.value = time
  }

  function dispose() {
    column.geometry.dispose()
    column.material.dispose()
  }
  return { body, column, leave, arrive, isClosed, isOver, draw, dispose }
}
