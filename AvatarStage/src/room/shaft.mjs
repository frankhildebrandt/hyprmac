/** Integrate a faint cone of suspended dust, clipped against the deck and opaque scenery. */
import { BackSide, Color, ConeGeometry, Mesh, ShaderMaterial, Vector3 } from 'three'

const down = new Vector3(0, -1, 0)
const vertexShader = `
  varying vec3 localPoint, eye, world;
  void main() {
    localPoint = position;
    eye = inverse(modelViewMatrix)[3].xyz;
    world = (modelMatrix * vec4(position, 1.)).xyz;
    gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.);
  }`

const fragmentShader = `
  varying vec3 localPoint, eye, world;
  uniform vec3 tint;
  uniform float opacity, time;

  // The fragment is on the far face of a unit cone. Trace back to its near face or cap.
  float span(vec3 p, vec3 ray) {
    vec3 metric = vec3(1., -1., 1.);
    float a = dot(ray * metric, ray);
    float b = dot(p * metric, ray);
    float c = min(0., dot(p * metric, p));
    float d = b*b - a*c;
    float end = 1.;
    if (abs(ray.y) > .00001) end = min(end, ((ray.y < 0. ? -1. : 0.) - p.y) / ray.y);
    if (d > 0. && abs(a) > .00001) {
      float edge = (sqrt(d) - b) / a;
      if (edge > 0.) end = min(end, edge);
    }
    return end;
  }

  float density(vec3 p) {
    float z = max(.0001, -p.y);
    float edge = max(0., 1. - dot(p.xz, p.xz) / (z*z));
    float envelope = (1. - smoothstep(.72, 1., z)) / (1. + 2.7 * z);
    return edge * envelope * (1. + .033 * sin(z * 24. + time * .43 + p.x * 17.));
  }

  void main() {
    vec3 ray = eye - localPoint;
    float low = 0., high = span(localPoint, ray);
    if (world.y < 0.) low = -world.y / max(.0001, cameraPosition.y - world.y);
    if (high <= low) discard;
    float amount = 0.;
    for (int i = 0; i < 4; ++i) {
      amount += density(localPoint + ray * mix(low, high, (float(i)+.5)*.25));
    }
    float distanceInAir = length(cameraPosition - world) * (high - low);
    gl_FragColor = vec4(tint, opacity * amount * .25 * (1. - exp(-distanceInAir * 1.42)));
    #include <colorspace_fragment>
  }`

export function shaft(parent) {
  const uniforms = {
    tint: { value: new Color() }, opacity: { value: 0 }, time: { value: 0 },
  }
  const material = new ShaderMaterial({
    uniforms, vertexShader, fragmentShader, side: BackSide, transparent: true, depthWrite: false, toneMapped: false,
  })
  const geometry = new ConeGeometry(1, 1, 64).translate(0, -.5, 0)
  const cone = new Mesh(geometry, material)
  cone.visible = false
  cone.renderOrder = -.5
  parent.add(cone)
  const direction = new Vector3()

  /** Without a cue there is no haze. */
  return (spot, cue, seconds) => {
    cone.visible = Boolean(cue)
    if (!cone.visible) return
    cone.name = spot.name + '_Haze'
    direction.subVectors(spot.target.position, spot.position)
    const range = direction.length()
    direction.normalize()
    const toDeck = direction.y < -.01 ? spot.position.y / -direction.y : 0
    const length = Math.min(range * 3 + .6, Math.max(range * 1.66, toDeck * 1.32))
    const radius = length * Math.tan(spot.angle)
    cone.position.copy(spot.position)
    cone.quaternion.setFromUnitVectors(down, direction)
    cone.scale.set(radius, length, radius)
    const energy = Math.sqrt(Math.max(spot.color.r, spot.color.g, spot.color.b))
    uniforms.opacity.value = cue.beam * cue.intensity * energy * .36
    uniforms.time.value = seconds
    uniforms.tint.value.copy(spot.color)
  }
}
