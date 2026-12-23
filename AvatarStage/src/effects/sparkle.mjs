/** Light rises around the figure in two ribbons, as if something had just been beamed in. */
import { Vector3 } from 'three'
import { sparks } from './cloud.mjs'

const flight = `
  uniform vec3 mark;
  uniform float height;

  vec3 fly(out float size) {
    float isDust = step(.62, seed.w);
    float start = seed.x * 2.3;
    float t = (age - start) / mix(1.7, 2.1, seed.y);
    float ribbon = seed.z < .5 ? 0. : 3.1416;
    float level = isDust > .5 ? t * (.55 + .6 * seed.y) + seed.y * .3 : t * 1.18;
    float angle = ribbon + start * 2.6 + level * 5.2 + (seed.y - .5) * mix(.35, 6.28, isDust);
    float radius = height * mix(.30, .24 + .3 * seed.z, isDust) * (1. + .22 * sin(level * 3.1));
    radius += height * .03 * (fract(seed.z * 17.) - .5) * 1.6;
    float alive = smoothstep(0., .12, t) * (1. - smoothstep(.62, 1., t));
    float blink = .62 + .38 * sin(age * mix(7., 15., seed.y) + seed.x * 50.);
    vec3 cyan = vec3(.2,.85,1.), gold = vec3(1.,.72,.32);
    tint = vec4(mix(mix(cyan, gold, step(.72, fract(seed.z * 9.))), vec3(1.), .25 * blink), alive * blink);
    size = height * mix(.016, .06, fract(seed.w * 13.) * fract(seed.w * 13.));
    return mark + vec3(cos(angle) * radius, level * height, sin(angle) * radius);
  }`

export const sparkle = (camera, { mark, height }) => sparks(
  1100, { mark: { value: new Vector3().copy(mark) }, height: { value: height } }, flight)
