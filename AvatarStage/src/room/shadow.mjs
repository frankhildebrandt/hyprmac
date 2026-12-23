/** Project the nearest surface along the softbox rays, measured up from the floor. */
import {
  Box3, Color, DoubleSide, LinearMipmapLinearFilter, Matrix4, Mesh, OrthographicCamera, PlaneGeometry,
  ShaderLib, ShaderMaterial, Vector3, WebGLRenderTarget,
} from 'three'

/** The mask is tuned for an area of this width in metres. A wider one keeps the same softness. */
const usualSpan = 4.8
const below = .06
const penumbra = .5
/** The layer of everything that touches the floor softly. */
const soft = 4

/** Each channel holds a shorter or longer falloff from the surface to its shadow. */
const heightMask = new ShaderMaterial({
  side: DoubleSide,
  uniforms: { range: { value: 1 } },
  vertexShader: ShaderLib.depth.vertexShader,
  fragmentShader: `
    uniform float range;
    void main() {
      float height = max(0., gl_FragCoord.z * range - ${below});
      gl_FragColor = exp(-height * vec4(39., 7., 2.4, .24));
    }`,
})

/** Sample higher parts of the figure with a wider penumbra, keeping the soles crisp. */
function receiver(mask) {
  const mesh = new Mesh(new PlaneGeometry(1, 1), new ShaderMaterial({
    transparent: true, depthWrite: false, toneMapped: false,
    uniforms: { mask: { value: mask }, sun: { value: 0 }, widening: { value: 0 }, backdrop: { value: new Color(0xffffff) } },
    vertexShader: `
      varying vec2 v;
      void main() {
        v = vec2(uv.x, 1. - uv.y);
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.);
      }`,
    fragmentShader: `
      varying vec2 v;
      uniform sampler2D mask;
      uniform float sun, widening;
      uniform vec3 backdrop;

      vec4 soften(float usual) {
        float level = max(0., usual - widening);
        vec2 d = vec2(.60, .24) * exp2(level) / vec2(textureSize(mask, 0));
        vec2 e = vec2(-d.y, d.x);
        return .25 * (textureLod(mask, v+d, level) + textureLod(mask, v-d, level)
                    + textureLod(mask, v+e, level) + textureLod(mask, v-e, level));
      }

      void main() {
        float contact = .41 * soften(1.).r + .21 * soften(2.18).g;
        float diffuse = .15 * soften(3.42 - .67 * sun).b + (.18 + .045 * sun) * soften(4.44 - 1.16 * sun).a;
        gl_FragColor = vec4(vec3(.04, .066, .105) * backdrop, contact + diffuse);
        #include <colorspace_fragment>
      }`,
  }))
  mesh.name = 'FloorShadow'
  mesh.rotation.x = -Math.PI / 2
  mesh.renderOrder = -1
  return mesh
}

export const castsOnFloor = mesh => mesh.layers.isEnabled(soft)

/** Switch the soft shadow of one mesh. */
export function touchFloor(mesh, isOn) {
  if (isOn) mesh.layers.enable(soft)
  else mesh.layers.disable(soft)
}

/** Opaque parts that cast shadows also touch the floor softly. Returns the space they take up. */
export function castOnFloor(root) {
  const shade = new Box3()
  root.updateWorldMatrix(true, true)
  root.traverse(o => {
    if (!o.isMesh || !o.castShadow) return
    touchFloor(o, true)
    shade.expandByObject(o)
  })
  return shade
}

/** The square on the floor that holds the shadows of all boxes, and the height above it. */
export function footprint(boxes, { x, y, z }) {
  const area = new Box3()
  for (const { min, max } of boxes) {
    for (const height of [Math.max(0, min.y), max.y]) {
      const slide = new Vector3(-x / y, 0, -z / y).multiplyScalar(height)
      area.expandByPoint(slide.clone().add(min).setY(height)).expandByPoint(slide.add(max).setY(height))
    }
  }
  const size = area.getSize(new Vector3()), center = area.getCenter(new Vector3())
  return {
    x: center.x, z: center.z, height: area.max.y + penumbra,
    span: Math.max(usualSpan, Math.max(size.x, size.z) + 2 * penumbra),
  }
}

export function floorShadow(scene, renderer, key) {
  const caster = new OrthographicCamera(-.5, .5, .5, -.5, 0, 1)
  caster.rotation.x = Math.PI / 2
  caster.layers.set(soft)
  const target = new WebGLRenderTarget(1024, 1024, { generateMipmaps: true, minFilter: LinearMipmapLinearFilter })
  const floor = receiver(target.texture)
  scene.add(floor)
  const shear = new Matrix4()
  const clear = new Color()

  /** Shear the upward view so a ray through any point lands at its true XZ floor intersection. */
  function project(boxes) {
    const { x, y, z } = key.position
    const area = footprint(boxes, key.position)
    floor.position.set(area.x, 0, area.z)
    floor.scale.set(area.span, area.span, 1)
    floor.material.uniforms.widening.value = Math.log2(area.span / usualSpan)
    heightMask.uniforms.range.value = caster.far = area.height + below
    caster.zoom = 1 / area.span
    caster.position.copy(floor.position).addScaledVector(key.position, -below / y)
    caster.updateProjectionMatrix()
    caster.projectionMatrix.multiply(shear.makeShear(0, 0, 0, 0, x / y, z / y))
    caster.projectionMatrixInverse.copy(caster.projectionMatrix).invert()
  }

  function cast(sun, boxes) {
    floor.material.uniforms.sun.value = sun
    project(boxes)
    const output = renderer.getRenderTarget()
    const { background, overrideMaterial } = scene
    const alpha = renderer.getClearAlpha()
    renderer.getClearColor(clear)
    try {
      renderer.setClearColor(0, 0)
      scene.background = null
      scene.overrideMaterial = heightMask
      renderer.setRenderTarget(target)
      renderer.render(scene, caster)
    } finally {
      renderer.setRenderTarget(output)
      scene.overrideMaterial = overrideMaterial
      scene.background = background
      renderer.setClearColor(clear, alpha)
    }
  }
  return { cast, backdrop: floor.material.uniforms.backdrop.value }
}
