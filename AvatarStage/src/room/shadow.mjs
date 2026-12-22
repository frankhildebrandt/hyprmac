/** Project the nearest surface along the softbox rays, measured up from the floor. */
import {
  Color, DoubleSide, LinearMipmapLinearFilter, Matrix4, Mesh, OrthographicCamera, PlaneGeometry,
  ShaderLib, ShaderMaterial, WebGLRenderTarget,
} from 'three'

const span = 4.8
const below = .06
const range = 3

/** Each channel holds a shorter or longer falloff from the surface to its shadow. */
const heightMask = new ShaderMaterial({
  side: DoubleSide,
  vertexShader: ShaderLib.depth.vertexShader,
  fragmentShader: `
    void main() {
      float height = max(0., gl_FragCoord.z * ${range.toFixed(1)} - ${below});
      gl_FragColor = exp(-height * vec4(39., 7., 2.4, .24));
    }`,
})

/** Sample higher parts of the figure with a wider penumbra, keeping the soles crisp. */
function receiver(mask) {
  const mesh = new Mesh(new PlaneGeometry(span, span), new ShaderMaterial({
    transparent: true, depthWrite: false, toneMapped: false,
    uniforms: { mask: { value: mask }, sun: { value: 0 }, backdrop: { value: new Color(0xffffff) } },
    vertexShader: `
      varying vec2 v;
      void main() {
        v = vec2(uv.x, 1. - uv.y);
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.);
      }`,
    fragmentShader: `
      varying vec2 v;
      uniform sampler2D mask;
      uniform float sun;
      uniform vec3 backdrop;

      vec4 soften(float level) {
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

/** Opaque parts that cast shadows also touch the floor softly. */
export function castOnFloor(root) {
  root.traverse(o => { if (o.isMesh && o.castShadow) o.layers.enable(4) })
}

export function floorShadow(scene, renderer, root, key) {
  const caster = new OrthographicCamera(-span / 2, span / 2, span / 2, -span / 2, 0, range)
  caster.rotation.x = Math.PI / 2
  caster.layers.set(4)
  const target = new WebGLRenderTarget(1024, 1024, { generateMipmaps: true, minFilter: LinearMipmapLinearFilter })
  const floor = receiver(target.texture)
  scene.add(floor)
  const shear = new Matrix4()
  const clear = new Color()

  /** Shear the upward view so a ray through any point lands at its true XZ floor intersection. */
  function project() {
    const { x, y, z } = key.position
    floor.position.copy(root.position).addScaledVector(key.position, -.55 / y)
    floor.position.y = 0
    caster.position.copy(floor.position).addScaledVector(key.position, -below / y)
    caster.updateProjectionMatrix()
    caster.projectionMatrix.multiply(shear.makeShear(0, 0, 0, 0, x / y, z / y))
    caster.projectionMatrixInverse.copy(caster.projectionMatrix).invert()
  }

  function cast(sun) {
    floor.material.uniforms.sun.value = sun
    project()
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
