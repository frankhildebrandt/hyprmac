/** A luminous glass plate. The slide keeps its own colours, light only plays around it. */
import {
  AdditiveBlending, Color, DoubleSide, Group, MathUtils, Mesh, PlaneGeometry, ShaderMaterial, Vector2, Vector3,
} from 'three'
import { blend, effects } from './blend.mjs'
import { projector } from './projector.mjs'
import { border, onGlass, ratioOf } from './layout.mjs'

const vertexShader = `
  varying vec2 v;
  void main() {
    v = uv;
    gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.);
  }`

const glass = `
  varying vec2 v;
  ${blend}
  uniform vec2 size, mark, extent, origin;
  uniform float seconds, alpha, glow, progress, talking;

  float stripe(float d, float r) {
    float w = max(.0004, fwidth(d) * .7);
    return 1. - smoothstep(r - w, r + w, abs(d));
  }

  /** The frame around the slide. The fourth value is its opacity. */
  vec4 frame(vec2 p, vec2 q, float edge) {
    vec3 cyan = vec3(.078,1.26,1.44), ice = vec3(.36,1.7,1.95);
    float rim = max(edge, (q.x + q.y - .0025) * .707);
    float ring = stripe(rim - .014, .00135);
    float cap = smoothstep(-.116, -.053, min(q.x, q.y));
    float wall = stripe(rim - .024, .00066);
    float ticks = step(.93, fract((p.x + p.y) * 25.)) * stripe(edge - .032, .003);
    float dash = step(.934, fract((p.x + p.y) * 11.)) * stripe(rim - .018, .0018);
    float halo = exp(-abs(rim - .014) * 70.);
    float spark = exp(-abs(p.x - sin(seconds * .47) * .53 * size.x) * 27.);
    float bar = stripe(q.y - .028, .0022) * step(abs(p.x), min(.067, size.x * .13));
    vec3 light = cyan * (.18 + .48*halo + ring + .34*ticks + .34*dash) + ice * (wall*cap + ring*spark + bar);
    float a = .24 * (1. - smoothstep(.018, .021, rim)) + .73*ring + .62*cap*wall + .22*halo + .43*ticks + .34*dash + bar;
    float line = stripe(p.y + size.y * .5 + .05, .0022 + .0022 * size.x) * step(abs(p.x), size.x * .5) * talking;
    float reached = smoothstep(.004, -.004, p.x + size.x * .5 - progress * size.x);
    float tip = exp(-abs(p.x + size.x * .5 - progress * size.x) * 60.);
    light = mix(light, mix(cyan * .3, ice * (.7 + tip), reached), line);
    return vec4(light, clamp(max(a, line * mix(.4, 1., reached)), 0., 1.));
  }

  /** The glass grows out of the corner next to the figure behind a rippling front. */
  vec4 unfold(vec4 colour, vec2 uv) {
    vec2 seed = (uv - origin) * size;
    float wave = length(seed) / length(max(abs(origin), abs(1. - origin)) * size);
    float turbulence = sin(seed.x*8. - seed.y*4. + seconds*1.4) * .044
      + sin(19.*seed.y + 4.*sin(4.2*seed.x) + seconds*2.) * .022
      + sin(45.*seed.y + 23.*seed.x + seconds*4.) * .004;
    float front = alpha * 1.35 - .13 - wave + turbulence;
    float filament = exp(-abs(front) * 76.) + .59 * exp(-abs(front + .026) * 180.);
    float breathe = exp(-abs(front) * 17.);
    float onset = 1. - smoothstep(.85, 1., alpha);
    float ripple = (.06 + .075 * sin(52.*wave - seconds*5. + turbulence*21.)) * breathe;
    float spark = pow(max(0., sin(207.*seed.y + sin(25.*seed.x) * 1.6)), 7.);
    colour.rgb += onset * vec3(.36,1.7,1.95) * (ripple + filament*.47 + breathe*spark*.30);
    colour.a *= max(smoothstep(-.067, .13, front), onset * (.44*filament + .51*breathe));
    return colour;
  }

  /**
   * An orange outline with a dark seam around the detail, round without a given width. It reads on any slide
   * and is bolder on a large display, because the camera stands further away.
   */
  vec4 highlight(vec4 colour, vec2 uv, float edge) {
    vec2 delta = (uv - mark) * size;
    float bold = pow(max(1., size.y / 1.3), .75);
    float d = length(delta) - clamp(min(size.x, size.y) * .055, .024, .054) * (1. + .055 * (sin(seconds * 2.7) * .5 + .5));
    if (extent.x > 0.) {
      vec2 b = abs(delta) - extent - .006;
      d = length(max(b, vec2(0.))) + min(max(b.x, b.y), 0.) - .014;
    }
    float arriving = 1. - smoothstep(.14, 1., glow);
    float shimmer = pow(max(0., cos(atan(delta.y, delta.x) - seconds * 2.6)), 8.);
    float inside = glow * (1. - smoothstep(-.01, 0., edge));
    float seam = exp(-abs(d - .023 * arriving) * 60. / bold) * .55 * inside;
    float line = stripe(d - .023 * arriving, .0048 * bold) * inside;
    colour.rgb = mix(colour.rgb, vec3(.01,.02,.03), seam);
    colour.rgb = mix(colour.rgb, vec3(1.,.36,.03) * (1. + .5 * shimmer), line);
    colour.a = max(colour.a, line);
    return colour;
  }

  void main() {
    vec2 p = (v - .5) * (size + 2. * ${border});
    vec2 uv = vec2(.5 + p.x / size.x, .5 - p.y / size.y);
    vec2 q = abs(p) - size * .5;
    float edge = max(q.x, q.y);
    vec4 colour = edge <= 0. ? vec4(artwork(uv), 1.) : frame(p, q, edge);
    colour = highlight(unfold(colour, uv), uv, edge);
    if (colour.a < .004 || alpha < .001) discard;
    gl_FragColor = colour;
    #include <colorspace_fragment>
  }`

/** The fan widens from the lens to the full width of the glass. */
const rays = `
  varying vec2 v;
  uniform float seconds, power, aperture;
  uniform vec3 tint;
  void main() {
    float x = (v.x - .5) / mix(aperture, 1., v.y);
    float edge = 1. - smoothstep(.38, .5, abs(x));
    float streak = pow(max(0., cos(240.*x + sin(11.*x + seconds))), 14.);
    float flare = pow(1. - v.y, 12.) * exp(-abs(x) * 7.);
    float intensity = edge * (.14*exp(-abs(x) * 3.) + .093*streak + .62*flare + .085*pow(v.y, 5.));
    gl_FragColor = vec4(tint, intensity * power);
    #include <colorspace_fragment>
  }`

const areaOf = ({ x, y, size }) => [x, y, size]

export function glassPlate() {
  const panel = new Group()
  panel.name = 'Display'
  const uniforms = {
    tint: { value: new Color() }, gleam: { value: new Color() },
    slide: { value: null }, outgoing: { value: null }, view: { value: new Vector3() }, oldView: { value: new Vector3() },
    ratios: { value: new Vector2(1, 1) }, fraction: { value: 1 }, effect: { value: 0 }, size: { value: new Vector2() },
    mark: { value: new Vector2() }, extent: { value: new Vector2() }, origin: { value: new Vector2() },
    seconds: { value: 0 }, alpha: { value: 0 }, glow: { value: 0 },
    progress: { value: 0 }, talking: { value: 0 }, aperture: { value: 0 }, power: { value: 0 },
  }
  const layer = (fragmentShader, options) => new Mesh(new PlaneGeometry(), new ShaderMaterial({
    uniforms, vertexShader, fragmentShader, side: DoubleSide, transparent: true, toneMapped: false,
    forceSinglePass: true, ...options,
  }))
  const screen = layer(glass), beam = layer(rays, { blending: AdditiveBlending, depthWrite: false })
  screen.renderOrder = beam.renderOrder = 2
  screen.name = 'Glass'
  beam.name = 'Light fan'
  panel.add(screen, beam)
  const light = projector(panel, beam, layer)

  function place(frame, { x, z }, outside, projector) {
    const { center, yaw, width, height, sign, above } = frame
    panel.position.set(center.x + x, center.y, center.z + z)
    panel.rotation.y = yaw
    uniforms.size.value.set(width, height)
    uniforms.origin.value.set(above ? .5 : sign > 0 ? 0 : 1, above ? 1 : .68)
    screen.scale.set(width + border * 2, height + border * 2, 1)
    uniforms.aperture.value = light.place(frame, outside, projector)
  }

  function show({ texture, view, outgoing, fraction, effect, alpha, reveal, retire, mark, markView, glow, progress, talking }, time) {
    const { x: width, y: height } = uniforms.size.value
    uniforms.slide.value = texture
    uniforms.outgoing.value = outgoing?.texture ?? null
    uniforms.view.value.set(...areaOf(view))
    uniforms.oldView.value.set(...areaOf(outgoing?.view ?? view))
    const shape = width / height
    uniforms.ratios.value.set(shape / ratioOf(texture), shape / ratioOf(outgoing?.texture ?? texture))
    uniforms.fraction.value = fraction
    uniforms.effect.value = effects[effect]
    uniforms.seconds.value = time
    uniforms.alpha.value = alpha
    const power = MathUtils.smoothstep(reveal, .06, .25) * (1 - MathUtils.smoothstep(retire, .75, .93))
    beam.visible = power > 0
    uniforms.power.value = power
    screen.visible = reveal > .12 && retire < .84
    light.show(alpha)
    uniforms.progress.value = progress
    uniforms.talking.value = talking
    uniforms.glow.value = mark ? glow : 0
    if (!mark) return
    const { x, y } = onGlass(mark, markView)
    uniforms.mark.value.set(x, y)
    uniforms.extent.value.set(
      width * (mark.width ?? 0) / (2 * markView.size), height * (mark.height ?? 0) / (2 * markView.size))
  }
  return { panel, get device() { return light.device }, place, show }
}
