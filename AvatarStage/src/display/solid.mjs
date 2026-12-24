/** Blocks of light that come out of the glass, each in front of its painted bar. */
import { BoxGeometry, Color, InstancedBufferAttribute, InstancedMesh, MathUtils, Matrix4, ShaderMaterial } from 'three'
import { height as cardHeight, width as cardWidth } from '../cards/style.mjs'

const { smoothstep } = MathUtils
/** The most bars of a chart times its most series. */
const most = 60
/** A wide block is not as deep as it is wide. The limit is a share of the height of the glass. */
const deepest = .13

const vertexShader = `
  attribute vec4 tint;
  varying vec2 v;
  varying vec3 side;
  varying vec4 colour;
  void main() {
    v = uv;
    side = normal;
    colour = tint;
    gl_Position = projectionMatrix * modelViewMatrix * instanceMatrix * vec4(position, 1.);
  }`

/** The front keeps the colour of the painted bar. The other sides differ in brightness, so that the depth shows without a lamp. */
const fragmentShader = `
  varying vec2 v;
  varying vec3 side;
  varying vec4 colour;
  void main() {
    vec2 rim = min(v, 1. - v) / max(fwidth(v), 1e-5);
    float edge = 1. - smoothstep(.6, 2., min(rim.x, rim.y));
    float lift = abs(side.y) > .5 ? 1.25 : abs(side.x) > .5 ? mix(.22, .5, v.y) : mix(.45, .95, v.y);
    vec3 light = colour.rgb * lift + (colour.rgb + .15) * edge * .35;
    gl_FragColor = vec4(mix(vec3(.004, .012, .02), light, colour.a), 1.);
    #include <colorspace_fragment>
  }`

/** How far the blocks have come out. A detail and the way to another slide need the flat glass. */
export const emergence = ({ alpha, reveal = alpha, retire = 0, fraction, outgoing, view }) =>
  smoothstep(reveal, .8, 1) * (1 - smoothstep(retire, 0, .18))
    * (outgoing ? smoothstep(fraction, .7, 1) : 1) * smoothstep(view.size, .9, 1)

/** Whose blocks are visible and how far. During a change those of the last slide sink first. */
export function standing(now) {
  const { fraction, outgoing, texture } = now
  if (!outgoing || fraction >= .5) return { texture, emerged: emergence(now) }
  return { texture: outgoing.texture, emerged: emergence({ ...now, ...outgoing, outgoing: undefined }) * (1 - smoothstep(fraction, 0, .3)) }
}

export function solids() {
  const geometry = new BoxGeometry().translate(0, 0, .5), tint = new InstancedBufferAttribute(new Float32Array(most * 4), 4)
  geometry.setAttribute('tint', tint)
  const mesh = new InstancedMesh(geometry, new ShaderMaterial({ vertexShader, fragmentShader, toneMapped: false }), most)
  mesh.name = 'Solid bars'
  mesh.frustumCulled = false
  mesh.visible = false
  const at = new Matrix4(), paint = new Color()

  /** The blocks are given in pixels of the card, the glass in metres. */
  function show(blocks, emerged, glass) {
    const seen = blocks.slice(0, most), scale = glass.width / cardWidth
    mesh.visible = seen.length > 0 && emerged > 0
    if (!mesh.visible) return
    mesh.count = seen.length
    seen.forEach(({ x, y, width, height, colour, light }, i) => {
      const depth = Math.min(width * scale, deepest * glass.height) * emerged
      at.makeScale(width * scale, Math.max(1e-4, height * scale), Math.max(1e-4, depth))
      at.setPosition((x + width / 2 - cardWidth / 2) * scale, (cardHeight / 2 - y - height / 2) * scale, .002)
      mesh.setMatrixAt(i, at)
      tint.setXYZW(i, ...paint.set(colour).toArray(), light)
    })
    mesh.instanceMatrix.needsUpdate = tint.needsUpdate = true
  }
  return { mesh, show }
}
