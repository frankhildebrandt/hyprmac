/** Draw the temporary grid in metres. After the front passes, only the new backdrop remains. */
import { dissolve } from './dissolve.mjs'

const gone = .4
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

/** A complete grid separates the old scene from the incoming sweep, even over plain white. */
const grid = `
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

  vec4 build() {
    vec2 p = surface() * 2.;
    vec2 linewidth = max(fwidth(p), vec2(.0001));
    vec2 edge = abs(fract(p - .5) - .5) / linewidth;
    float line = 1. - smoothstep(.1, 1.35, min(edge.x, edge.y));
    float pin = 1. - smoothstep(.35, 3.1, length(edge));
    float cell = hash(floor(p));
    float x = 2. * screen.x - 1.;
    float level = screen.y * .76 + .13 * x*x + .018 * sin(7. * x + 3. * screen.y);
    float distance = (progress - .576) * 2.71 - .052 - level;
    float offset = distance + (cell - .5) * .063;
    float lift = clamp(screen.y*.74 + .26*abs(x),0.,1.);
    float wash = smoothstep(.404,.51,progress - .038*lift);
    float lit = smoothstep(-.41, -.18, distance) * (1. - smoothstep(.025, .24, distance));
    float skyline = exp(-abs(distance) * 200.) + .15 * exp(-abs(distance) * 39.);
    float tile = smoothstep(-.024, .077, offset);
    vec3 grid = mix(vec3(.002,.012,.034), vec3(.007,.044,.090), .16 + .31*cell + .5*lit);
    vec3 light = vec3(.11,.79,1.);
    vec3 col = grid;

    float fade = 1. - smoothstep(.10,.25,distance);
    float wire = (.115 + .54 * lit) * line + pin * (.37 + .61 * lit);
    float soft = (.067 + .15 * cell) * exp(-abs(offset) * 35.);
    col += light * (wire + soft + skyline * .91) * fade;
    col += vec3(.56, .64, .75) * smoothstep(.55, 1., skyline) * fade;
    float film = max(1. - tile, smoothstep(.0, .6, skyline) * fade);
    return vec4(mix(darkStage(), col, wash), film);
  }`

const passage = `
  ${projection}
  ${dissolve}
  ${grid}
  vec4 transition(out float blur) {
    blur = 0.;
    if (progress < ${gone}) return dissolveOut(progress / ${gone}, blur);
    return build();
  }`

export const fragmentShader = `
  ${passage}
  uniform vec3 base, priorBase;
  void main() {
    vec3 colour = base;
    if (progress < 1.) {
      float blur;
      vec4 mask = transition(blur);
      colour = mix(progress < ${gone} ? priorBase : base, mask.rgb, mask.a);
    }
    gl_FragColor = vec4(colour, 1.);
    #include <colorspace_fragment>
  }`
