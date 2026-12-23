/** Snow falls through the whole picture, in front of the figure and behind it. It lies on the floor for a moment and melts. */
import { sparks } from './cloud.mjs'
import { frame, frameOf } from './frame.mjs'

/** New flakes come in this time. The last ones then have enough time to land. */
export const snowing = 9

const flight = `
  ${frame}
  vec3 fly(out float size) {
    vec4 odd = fract(seed * vec4(37., 53., 71., 97.));
    float isNear = step(.93, odd.w);
    float sky = middle.y + reach.y * 1.25;
    float seconds = mix(4., 7.5, seed.y) * mix(1., .72, isNear);
    float round = age / seconds + seed.x;
    float t = fract(round), start = age - t * seconds;
    float drop = min(1., t / .82);

    float drift = sin(age * mix(.5, 1.1, seed.z) + seed.w * 40.) * .07 + sin(age * .4) * .05;
    float x = (seed.z * 2. - 1.) * 1.35 * reach.x + drift * reach.y;
    float depth = mix(-2.2, .9, seed.w) * reach.y;
    vec3 place = middle + right * x + back * mix(depth, reach.y * 1.7, isNear);
    place.y = mix(sky, .008, drop);

    float falls = step(0., start) * (1. - step(${snowing.toFixed(1)}, start));
    float melts = 1. - smoothstep(.86, 1., t);
    size = reach.y * mix(.034, .085, odd.x * odd.x) * mix(1., 2.4, isNear);
    tint = vec4(mix(vec3(.62,.82,1.), vec3(1.), odd.y), falls * melts * smoothstep(0., .05, t) * mix(mix(.4, .85, odd.z), .3, isNear));
    return place;
  }`

export const snow = (camera, subject) => sparks(1500, frameOf(camera, subject), flight)
