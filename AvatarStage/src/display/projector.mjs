/** The projector in metres, from its foot to the top of the lens. */
import {
  AdditiveBlending, CircleGeometry, Color, Float32BufferAttribute, Group, LatheGeometry, Mesh,
  MeshBasicMaterial, MathUtils, Vector2,
} from 'three'

const height = .122, aperture = .112
const profile = [
  [0, 0, 0x030913], [.145, 0, 0x030913], [.168, .013, 0x091625], [.17, .024, 0x101e31],
  [.194, .032, 0x192e42], [.202, .041, 0x385567], [.202, .049, 0x12273a], [.199, .053, 0x06101c],
  [.198, .056, 0x184966], [.198, .060, 0x46bcdb], [.198, .064, 0x0e2939], [.201, .067, 0x192b3e],
  [.201, .079, 0x1d334a], [.196, .086, 0x708298], [.181, .091, 0x2d5168], [.161, .091, 0x183853],
  [.14, .089, 0x122039], [.124, .088, 0x080e20], [.097, .086, 0x122741], [.087, .093, 0x6a859b],
  [.08, .101, 0x3b586e], [.078, .103, 0x122336], [.068, .105, 0x004064], [.059, .109, 0x00cbfb],
  [aperture / 2, .116, 0x0ae7ff], [.047, .119, 0x24f8ff], [0, height, 0x66ffff],
]

/** A pair of soft reflections on the casing keeps the rim legible in any light. */
function casing() {
  const segments = 48
  const body = new LatheGeometry(profile.map(([r, y]) => new Vector2(r, y)), segments)
  const colours = []
  for (let i = 0; i <= segments; i++) {
    const a = 2 * Math.PI * i / segments
    const light = .73 + .33 * Math.cos(a + .48) + .62 * Math.cos(a + 1.14) ** 18 + .4 * Math.cos(a - .93) ** 36
    for (const [radius, , tint] of profile) {
      const colour = new Color(tint)
      if (radius > .07) colour.multiplyScalar(light)
      colours.push(...colour.toArray())
    }
  }
  body.setAttribute('color', new Float32BufferAttribute(colours, 3))
  return body
}

const shade = `
  varying vec2 v;
  uniform float alpha;
  void main() {
    float cover = 1. - smoothstep(.2, .48, length(v - .5));
    gl_FragColor = vec4(.001, .009, .018, alpha * .77 * cover);
  }`

const glint = `
  varying vec2 v;
  uniform float alpha;
  uniform vec3 gleam;
  void main() {
    vec2 p = (v - .5) * 2.;
    float glow = exp(-length(p * vec2(4., 3.))) + .73 * exp(-abs(p.x)*3. - abs(p.y)*23.);
    gl_FragColor = vec4(gleam, alpha * .91 * glow * (1. - smoothstep(.68, 1., length(p))));
  }`

export function projector(panel, fan, layer) {
  const material = new MeshBasicMaterial({ vertexColors: true, transparent: true, toneMapped: false, fog: false })
  const device = new Mesh(casing(), material)
  device.name = 'Projector'
  device.renderOrder = 1
  const shadow = layer(shade, { depthWrite: false, uniforms: { alpha: { value: 0 } } })
  shadow.name = 'Contact shadow'
  shadow.rotation.x = -Math.PI / 2
  const glow = layer(glint, { depthWrite: false, blending: AdditiveBlending })
  glow.name = 'Lens glow'
  glow.renderOrder = 3
  panel.add(device, shadow, glow)
  const stand = new Group()
  const lens = new Mesh(new CircleGeometry(aperture / 2, 48), new MeshBasicMaterial({
    transparent: true, toneMapped: false, fog: false, polygonOffset: true, polygonOffsetFactor: -1, polygonOffsetUnits: -1,
  }))
  lens.rotation.x = -Math.PI / 2
  lens.renderOrder = 1.5
  stand.add(lens)
  let contact = 1, model
  const { tint, gleam } = fan.material.uniforms
  const colours = device.geometry.attributes.color, original = colours.array.slice()
  const cyan = new Color(.11, .88, 1), flare = new Color(.025, .89, 1)
  let tinted

  /** Keep the reflections on the casing and the brightness gradient across the lens. */
  function illuminate(color) {
    if (tinted === Boolean(color) && (!color || tint.value.equals(color))) return
    tinted = Boolean(color)
    tint.value.copy(color ?? cyan)
    if (color) gleam.value.copyLinearToSRGB(color)
    else gleam.value.copy(flare)
    if (!color) colours.array.set(original)
    else for (let i = 0; i < colours.count; i++) {
      const [radius, y] = profile[i % profile.length]
      if (radius > .07 && (y < .056 || y > .064)) continue
      const brightness = original[3 * i + 2]
      colours.setXYZ(i, brightness * color.r, brightness * color.g, brightness * color.b)
    }
    colours.needsUpdate = true
  }

  /** The cone meets the luminous line around the lower edge of the slide. */
  function place({ center, width, height: tall, lift }, outside, projector) {
    illuminate(projector?.color)
    const hanging = Math.max(lift, outside)
    const scale = MathUtils.lerp(MathUtils.clamp(.83 + .069 * width, .92, 1.34), .9 - .18 * lift, hanging)
    const y = MathUtils.lerp(-center.y, -tall / 2 - .23, hanging)
    if (model !== projector?.model) {
      model?.removeFromParent()
      stand.removeFromParent()
      model = projector?.model
      if (model) panel.add(stand)
    }
    const source = y + (model ? projector.outlet.y : height) * scale, rim = -tall / 2 - .014
    if (model) {
      if (model.parent !== stand) stand.add(model)
      stand.position.set(-projector.outlet.x * scale, y, -projector.outlet.z * scale)
      stand.scale.setScalar(scale)
      lens.position.copy(projector.outlet)
      lens.material.color.copy(tint.value)
    }
    device.position.set(0, y, 0)
    device.scale.set(scale, scale, .72 * scale)
    fan.position.set(0, (source + rim) / 2, 0)
    fan.scale.set(width, rim - source, 1)
    contact = 1 - hanging
    shadow.visible = contact > 0
    shadow.position.set(0, .003 - center.y, 0)
    shadow.scale.set(.64 * scale, .48 * scale, 1)
    glow.position.set(0, source, .048 * scale)
    glow.scale.set(.69 * scale, .26 * scale, 1)
    return aperture * scale / width
  }
  function show(alpha) {
    device.visible = !model && alpha >= .001
    stand.visible = alpha >= .001
    if (model) stand.traverse(part => {
      if (part.isMesh) part.material.opacity = alpha
    })
    material.opacity = alpha
    shadow.material.uniforms.alpha.value = alpha * contact
  }
  return { get device() { return model ? stand : device }, place, show }
}
