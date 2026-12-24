/** Rockets rise right behind the figure, in front of a large display, and burst in the upper half of the picture. */
import { frame, frameOf } from './frame.mjs'
import { sparks } from './cloud.mjs'

/** Every spark draws a tail of so many points. */
const rockets = 9, sparksEach = 170, points = 9

const flight = `
  ${frame}
  attribute float number;

  float random(float n) { return fract(sin(n * 91.17) * 4751.31); }

  vec3 colour(float n) {
    n = mod(n, 4.);
    if (n < 1.) return vec3(.05,.6,1.);
    if (n < 2.) return vec3(1.,.22,.08);
    if (n < 3.) return vec3(1.,.6,.1);
    return vec3(.55,.2,1.);
  }

  vec3 fly(out float size) {
    float rocket = floor(number / ${(sparksEach * points).toFixed(1)});
    float tail = mod(number, ${points.toFixed(1)});
    float spark = floor(number / ${points.toFixed(1)});
    float start = rocket * .46 + random(rocket) * .3;
    float t = age - start - tail * .017;
    float climb = .75;
    vec2 goal = vec2((mod(rocket * 3., 7.) / 6. - .5) * 1.5 * reach.x, reach.y * mix(.32, .74, random(rocket + 4.)));
    vec2 base = vec2(goal.x * .8, -reach.y * .7);
    float rise = 1. - pow(1. - clamp(t / climb, 0., 1.), 2.2);
    vec3 centre = middle + right * mix(base.x, goal.x, rise) + up * mix(base.y, goal.y, rise) - back * .2;
    float burst = max(0., t - climb);
    float a = random(spark) * 6.2832, b = acos(2. * random(spark + .37) - 1.);
    vec3 direction = vec3(sin(b) * cos(a), sin(b) * sin(a), cos(b));
    float speed = reach.y * mix(1.5, 1.95, random(spark + .71));
    float spread = (1. - exp(-2.7 * burst)) / 2.7;
    vec3 place = centre + (right * direction.x + up * direction.y + back * direction.z * .06) * speed * spread;
    place -= up * reach.y * .16 * burst * burst;
    float life = 1. - smoothstep(.75, 1.75, burst + .25 * random(spark + .13));
    float flicker = .72 + .28 * sin(age * 34. + spark * 2.4);
    float isRising = step(0., t) * step(t, climb);
    float lead = isRising * step(random(spark + .53), .03);
    float glow = burst > 0. ? life * mix(1., flicker, smoothstep(.4, .9, burst)) : lead * .8;
    vec3 hot = mix(colour(rocket), vec3(1.), .8 * exp(-burst * 9.));
    tint = vec4(hot, step(0., t) * glow * pow(.8, tail) * .8);
    size = reach.y * (burst > 0. ? mix(.052, .022, tail / ${(points - 1).toFixed(1)}) : .05);
    return place;
  }`

export function fireworks(camera, subject) {
  return sparks(rockets * sparksEach * points, frameOf(camera, subject), flight)
}
