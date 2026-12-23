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
  uniform float grid, priorGrid, pulse, house, seconds;
  /** Side of the upper corner from -1 to 1, age and strength. */
  uniform vec3 ripple, rippleTint;
  const vec3 cyan = vec3(.11,.79,1.);

  /** The place on the floor or on the far wall in metres, for the lines and for distances. */
  vec2 surface(out vec3 point) {
    vec2 facing = length(forward) < .001 ? vec2(0., -1.) : normalize(forward);
    vec2 side = vec2(-facing.y, facing.x);
    float rear = dot(anchor.xz - cameraPosition.xz, facing) + 2.5;
    float wall = max(.01, rear) / max(.001, dot(ray.xz, facing));
    float ground = max(.0, cameraPosition.y) / max(.0001, -ray.y);
    float depth = ray.y < -.0001 ? min(ground, wall) : wall;
    point = cameraPosition + ray * depth;
    float height = point.y + dot(ray.xz, facing) * (depth - wall);
    return vec2(dot(point.xz, side), height);
  }

  vec2 surface() {
    vec3 point;
    return surface(point);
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

  /** On some lines of one direction a small light travels through the grid now and then. */
  float traffic(float across, float along, float width) {
    float line = floor(across + .5);
    float lane = hash(vec2(line, 7.3));
    float way = lane < .5 ? 1. : -1.;
    float lap = way * along / 34. - seconds * mix(.028, .05, fract(lane * 13.)) + lane * 9.;
    float busy = step(.52, hash(vec2(line, floor(lap))));
    float place = fract(lap);
    float trail = smoothstep(.06, .0, place) * smoothstep(0., .0025, place);
    float near = exp(-abs(across - line) / width * .55);
    return busy * trail * near;
  }

  vec3 life(vec2 p) {
    vec2 width = max(fwidth(p), vec2(.0001));
    return vec3(.3,.9,1.) * (traffic(p.x, p.y, width.x) + traffic(p.y + 40., p.x, width.y));
  }

  /** A wave of colour that runs along the lines, away from the corner where a notice has arrived. */
  vec3 wave(vec2 p) {
    if (ripple.y < 0. || ripple.z <= 0.) return vec3(0.);
    vec2 edge = abs(fract(p - .5) - .5) / max(fwidth(p), vec2(.0001));
    float wire = 1. - smoothstep(.1, 1.8, min(edge.x, edge.y));
    vec2 way = (screen - vec2(.5 + .42 * ripple.x, .9)) * vec2(aspect, 1.);
    float behind = ripple.y * .95 - length(way);
    float glow = behind < 0. ? exp(behind * 30.) : exp(-behind * 3.4);
    return rippleTint * ripple.z * glow * exp(-ripple.y * .8) * (1. - smoothstep(2., 3., ripple.y)) * (.14 + 1.5 * wire);
  }

  /** The empty holodeck. Its lines are brightest where the figure stands. */
  vec3 holodeck(float strength) {
    vec2 p = surface() * 2.;
    vec2 middle = (screen - vec2(.5, .34)) * vec2(aspect, 1.);
    vec3 lines = lattice(p, hash(floor(p)), strength * (.2 + .5 * exp(-dot(middle, middle) * 3.)), 1.);
    return (lines + life(p) * .75 + wave(p)) * house;
  }

  /** Three rings run from the figure over the floor and up the wall. The grid lights up behind them. */
  vec3 rings(vec3 colour) {
    vec3 point;
    vec2 p = surface(point) * 2.;
    float away = length(point - vec3(anchor.x, 0., anchor.z));
    float wake = 0., crest = 0.;
    for (int i = 0; i < 3; ++i) {
      float t = pulse - float(i) * .5;
      float d = away - t * 3.6;
      float strength = step(0., t) * exp(-t * .55) * (1. - .22 * float(i));
      wake += strength * (d < 0. ? exp(d * .9) : exp(-d * 14.));
      crest += strength * exp(-abs(d) * 13.);
    }
    float cell = hash(floor(p));
    vec3 lines = lattice(p, cell, 1.5, 1.5) + cyan * (.05 + .3 * cell * cell) * min(1.2, wake);
    return mix(colour, lines, min(.94, wake * 1.15)) + cyan * crest * .7;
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
    if (pulse >= 0.) colour = rings(colour);
    gl_FragColor = vec4(colour, 1.);
    #include <colorspace_fragment>
  }`
