/** Particles whose whole flight is a function of their seed and their age. The graphics card moves them. */
import {
  BufferAttribute, BufferGeometry, Group, InstancedBufferAttribute, InstancedBufferGeometry, Mesh,
  PlaneGeometry, Points, ShaderMaterial, Vector4,
} from 'three'
import { overPage } from './page.mjs'

/** The same four random numbers per particle at every run, so that a film can repeat the picture. */
export function seeds(count) {
  let state = 7
  const next = () => {
    state = state + 0x6d2b79f5 | 0
    let t = Math.imul(state ^ state >>> 15, 1 | state)
    t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t
    return ((t ^ t >>> 14) >>> 0) / 4294967296
  }
  return Float32Array.from({ length: count * 4 }, next)
}

function finish(object, material, geometry) {
  object.frustumCulled = false
  object.renderOrder = 3
  const { uniforms } = material
  /** page is the part of the picture that the display covers. */
  function draw(age, pixels, page) {
    uniforms.age.value = age
    uniforms.pixels.value = pixels
    if (page) uniforms.page.value.fromArray(page)
  }
  function dispose() {
    geometry.dispose()
    material.dispose()
  }
  return { object, draw, dispose }
}

const shared = () => ({ age: { value: 0 }, pixels: { value: 1 }, page: { value: new Vector4(1, 1, -1, -1) } })
const soft = `
  varying vec4 tint;
  void main() {
    float d = length(gl_PointCoord - .5) * 2.;
    float light = exp(-d * d * 7.) + .7 * smoothstep(.34, .0, d);
    float strength = tint.a * light * (1. - smoothstep(.8, 1., d));
    gl_FragColor = vec4(tint.rgb, 1.);
    #include <colorspace_fragment>
    gl_FragColor = vec4(gl_FragColor.rgb * strength, min(1., strength) * .7);
  }`

/** Glowing points. They brighten a dark room and still leave their colour in front of a white one. The shader sets tint, position and diameter in metres. */
export function sparks(count, uniforms, flight) {
  const geometry = new BufferGeometry()
  geometry.setAttribute('position', new BufferAttribute(new Float32Array(count * 3), 3))
  geometry.setAttribute('seed', new BufferAttribute(seeds(count), 4))
  geometry.setAttribute('number', new BufferAttribute(Float32Array.from({ length: count }, (_, i) => i), 1))
  const material = new ShaderMaterial({
    uniforms: { ...shared(), ...uniforms }, transparent: true, depthWrite: false, premultipliedAlpha: true,
    toneMapped: false, fragmentShader: soft,
    vertexShader: `
      attribute vec4 seed;
      varying vec4 tint;
      uniform float age, pixels;
      ${overPage}
      ${flight}
      void main() {
        float size;
        vec4 place = viewMatrix * vec4(fly(size), 1.);
        gl_Position = projectionMatrix * place;
        tint.a *= beside(gl_Position.xy / gl_Position.w);
        gl_PointSize = max(1.5, size * projectionMatrix[1][1] * pixels / -place.z * .5);
      }`,
  })
  return finish(new Points(geometry, material), material, geometry)
}

/** Small sheets of paper. The shader returns the place of a corner in the room and sets its tint. */
export function papers(count, uniforms, flight) {
  const plane = new PlaneGeometry(), geometry = new InstancedBufferGeometry()
  geometry.index = plane.index
  geometry.attributes = { ...plane.attributes }
  geometry.instanceCount = count
  geometry.setAttribute('seed', new InstancedBufferAttribute(seeds(count), 4))
  const material = new ShaderMaterial({
    uniforms: { ...shared(), ...uniforms }, transparent: true, side: 2, toneMapped: false,
    vertexShader: `
      attribute vec4 seed;
      varying vec4 tint;
      uniform float age, pixels;
      ${overPage}
      ${flight}
      void main() {
        gl_Position = projectionMatrix * viewMatrix * vec4(fly(), 1.);
        tint.a *= beside(gl_Position.xy / gl_Position.w);
      }`,
    fragmentShader: `
      varying vec4 tint;
      void main() {
        if (tint.a < .01) discard;
        gl_FragColor = tint;
        #include <colorspace_fragment>
      }`,
  })
  const group = new Group()
  group.add(Object.assign(new Mesh(geometry, material), { frustumCulled: false, renderOrder: 3 }))
  return finish(group, material, geometry)
}
