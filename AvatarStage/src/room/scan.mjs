/** Draw colour, photo and the temporary grid in metres. Behind the front only the new look remains. */
import { dissolve } from './dissolve.mjs'

/** Share of the change in which the old look dissolves. */
export const gone = .4
export const vertexShader = `
  varying vec2 screen;
  varying vec3 ray;
  varying vec2 forward;
  varying float aspect;
  void main() {
    screen = uv;
    vec2 scale = vec2(projectionMatrix[0][0], projectionMatrix[1][1]);
    aspect = scale.y / scale.x;
    ray = (vec4(position.xy / scale, -1., 0.) * viewMatrix).xyz;
    forward = (vec4(0., 0., -1., 0.) * viewMatrix).xz;
    gl_Position = vec4(position.xy, .99999, 1.);
  }`

const projection = `
  varying vec2 screen;
  varying vec3 ray;
  varying vec2 forward;
  varying float aspect;
  uniform vec3 anchor;
  uniform float progress;`

/** A complete grid separates the old scene from the incoming sweep. It can also stay as the backdrop. */
const lattice = `
  uniform float grid, priorGrid;
  const vec3 cyan = vec3(.11,.79,1.);

  vec2 surface() {
    vec2 facing = length(forward) < .001 ? vec2(0., -1.) : normalize(forward);
    vec2 side = vec2(-facing.y, facing.x);
    float rear = dot(anchor.xz - cameraPosition.xz, facing) + 2.5;
    float wall = max(.01, rear) / max(.001, dot(ray.xz, facing));
    float ground = max(.0, cameraPosition.y) / max(.0001, -ray.y);
    float depth = ray.y < -.0001 ? min(ground, wall) : wall;
    vec3 point = cameraPosition + ray * depth;
    float height = point.y + dot(ray.xz, facing) * (depth - wall);
    return vec2(dot(point.xz, side), height);
  }

  vec3 lattice(vec2 p, float cell, float lit, float fade) {
    vec2 linewidth = max(fwidth(p), vec2(.0001));
    vec2 edge = abs(fract(p - .5) - .5) / linewidth;
    float line = 1. - smoothstep(.1, 1.35, min(edge.x, edge.y));
    float pin = 1. - smoothstep(.35, 3.1, length(edge));
    float wire = (.115 + .54 * lit) * line + pin * (.37 + .61 * lit);
    vec3 panel = mix(vec3(.002,.012,.034), vec3(.007,.044,.090), .16 + .31*cell + .5*lit);
    return panel + cyan * wire * fade;
  }

  /** The empty holodeck. Its lines are brightest where the figure stands. */
  vec3 holodeck(float strength) {
    vec2 p = surface() * 2.;
    vec2 middle = (screen - vec2(.5, .34)) * vec2(aspect, 1.);
    return lattice(p, hash(floor(p)), strength * (.2 + .5 * exp(-dot(middle, middle) * 3.)), 1.);
  }

  vec4 build() {
    vec2 p = surface() * 2.;
    float cell = hash(floor(p));
    float x = 2. * screen.x - 1.;
    float level = screen.y * .76 + .13 * x*x + .018 * sin(7. * x + 3. * screen.y);
    float distance = (progress - .576) * 2.71 - .052 - level;
    float offset = distance + (cell - .5) * .063;
    float lift = clamp(screen.y*.74 + .26*abs(x),0.,1.);
    float wash = max(priorGrid, smoothstep(.404,.51,progress - .038*lift));
    float lit = smoothstep(-.41, -.18, distance) * (1. - smoothstep(.025, .24, distance));
    float skyline = exp(-abs(distance) * 200.) + .15 * exp(-abs(distance) * 39.);
    float tile = smoothstep(-.024, .077, offset);
    float fade = 1. - smoothstep(.10,.25,distance);
    vec3 col = lattice(p, cell, lit, fade);
    if (priorGrid > .5) col = mix(holodeck(1.), col, smoothstep(.4, .52, progress));
    float soft = (.067 + .15 * cell) * exp(-abs(offset) * 35.);
    col += cyan * (soft + skyline * .91) * fade;
    col += vec3(.56, .64, .75) * smoothstep(.55, 1., skyline) * fade;
    float film = max(1. - tile, smoothstep(.0, .6, skyline) * fade);
    return vec4(mix(darkStage(), col, wash), film);
  }`

const passage = `
  ${projection}
  ${dissolve}
  ${lattice}
  vec4 transition(out float blur) {
    blur = 0.;
    if (progress < ${gone}) return dissolveOut(progress / ${gone}, blur);
    return build();
  }`

/** Fill the picture without distortion. The crop keeps the focus as close to the middle as it can. */
const wall = `
  uniform vec3 base, priorBase;
  uniform vec4 crop, priorCrop;
  uniform sampler2D photo, priorPhoto;
  uniform float level, reveal;

  vec3 wall(sampler2D source, vec4 crop, vec3 ground, float blur) {
    if (crop.w == 0.) return ground;
    float ratio = aspect / crop.w;
    vec2 size = min(vec2(ratio, 1. / ratio), vec2(1.)) / crop.z;
    vec2 start = clamp(crop.xy - size * .5, vec2(0.), 1. - size);
    vec2 uv = .5 + (screen - .5) * (1. - .018 * blur);
    vec4 colour = texture2D(source, start + size * uv, 4.65 * blur);
    return mix(ground, colour.rgb * level, colour.a);
  }`

export const fragmentShader = `
  ${passage}
  ${wall}
  void main() {
    vec3 colour = grid > .5 ? holodeck(1.) : wall(photo, crop, base, 0.);
    if (progress < 1. && reveal > .5) {
      float blur;
      vec4 mask = transition(blur);
      if (progress < ${gone}) colour = wall(priorPhoto, priorCrop, priorBase, blur);
      colour = mix(colour, mask.rgb, mask.a);
    }
    gl_FragColor = vec4(colour, 1.);
    #include <colorspace_fragment>
  }`
