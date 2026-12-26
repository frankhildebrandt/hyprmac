/**
 * The picture of a recorded person. The upper half of the movie holds the colours, the lower half how opaque they
 * are. The person looks natural or like a projection of the holodeck.
 */
import { Mesh, PlaneGeometry, ShaderMaterial, SRGBColorSpace, Vector2 } from 'three'

const vertexShader = `
  varying vec2 v;
  void main() {
    v = uv;
    gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.);
  }`

/** The graphics card has decoded the colours of a canvas, but not those of a video. The opacity was never a colour. */
const fragmentShader = `
  varying vec2 v;
  uniform sampler2D movie;
  uniform vec2 size, fade;
  uniform float hologram, time;
  const vec3 cyan = vec3(.08, .62, .95);

  float inside(float y) { return clamp(y, 1.5 / size.y, 1. - 1.5 / size.y); }
  #ifdef IS_VIDEO
    vec3 decoded(vec4 texel) { return sRGBTransferEOTF(texel).rgb; }
    float encoded(float value) { return value; }
  #else
    vec3 decoded(vec4 texel) { return texel.rgb; }
    float encoded(float value) { return pow(value, 1. / 2.2); }
  #endif
  vec3 color(vec2 p) { return decoded(texture2D(movie, vec2(p.x, .5 + .5 * inside(p.y)))); }
  float opacity(vec2 p) { return smoothstep(.35, .9, encoded(texture2D(movie, vec2(p.x, .5 * inside(p.y))).r)); }

  /** Strong along the outline and 0 within the person. */
  float rim() {
    float around = 0.;
    for (int i = 0; i < 12; i++) {
      float angle = float(i) * .5236;
      around += opacity(v + 9. * vec2(cos(angle), sin(angle)) / size);
    }
    return smoothstep(0., .75, 1. - around / 12.);
  }

  /** What leaves the picture at its sides or beside the desk fades out instead of ending in a straight line. */
  float visible() {
    float sides = smoothstep(0., .14, v.x) * smoothstep(0., .02, 1. - v.x);
    return opacity(v) * sides * smoothstep(fade.x, fade.y, v.y);
  }

  void main() {
    float alpha = visible();
    if (alpha < THRESHOLD) discard;
    vec3 seen = color(v);
    float edge = opacity(v) * rim(), light = dot(seen, vec3(.2126, .7152, .0722));
    vec3 natural = seen * vec3(.93, .98, 1.04) + .35 * edge * cyan;

    float lines = .5 + .5 * sin(.9 * v.y * size.y - 5. * time);
    vec3 projected = 1.25 * mix(seen, light * vec3(.35, 1.05, 1.5), .78) + vec3(0., .035, .06);
    projected = projected * (.8 + .2 * lines) + 1.3 * edge * cyan;
    float shimmer = (.9 + .03 * sin(23. * time) + .03 * sin(7.3 * time)) * (.86 + .1 * lines);

    gl_FragColor = vec4(mix(natural, projected, hologram), alpha * mix(1., shimmer, hologram));
    #include <colorspace_fragment>
  }`

/** The waves of the shimmer lose their shape in very large numbers. */
const longest = 1000

const material = (uniforms, threshold, options) => new ShaderMaterial({
  vertexShader, fragmentShader, uniforms, transparent: true, toneMapped: false, ...options,
  defines: { THRESHOLD: threshold, ...uniforms.movie.value.colorSpace === SRGBColorSpace && { IS_VIDEO: '' } },
})

/** Lights behind the person are often drawn later. This invisible copy keeps them from shining through. */
function shield(geometry, uniforms) {
  const mesh = new Mesh(geometry, material(uniforms, '.9', { colorWrite: false }))
  mesh.name = 'Shield'
  return mesh
}

export function person(movie) {
  const size = new Vector2(movie.image.width, movie.image.height / 2)
  const uniforms = { movie: { value: movie }, size: { value: size }, fade: { value: new Vector2(-1, 0) }, hologram: { value: 0 }, time: { value: 0 } }
  const mesh = new Mesh(new PlaneGeometry(1, 1), material(uniforms, '.004', { depthWrite: false }))
  mesh.name = 'Person'
  mesh.add(shield(mesh.geometry, uniforms))

  /** The middle and the lower edge of the picture, its size in metres and where its lower end fades. */
  function place({ x, y, width, height, fade }) {
    mesh.position.set(x, y + height / 2, 0)
    mesh.scale.set(width, height, 1)
    uniforms.fade.value.set(...fade)
  }

  /** hologram goes from 0 for the natural look to 1. */
  function draw(hologram, time) {
    uniforms.hologram.value = hologram
    uniforms.time.value = time % longest
  }
  return { mesh, place, draw }
}
