/** Two cannons in the lower corners shoot paper into the picture. It flutters down and stays on the floor for a moment. */
import { frame, frameOf } from './frame.mjs'
import { papers } from './cloud.mjs'

const flight = `
  ${frame}
  vec3 colour(float n) {
    if (n < .2) return vec3(.08,.72,1.);
    if (n < .4) return vec3(1.,.33,.22);
    if (n < .58) return vec3(1.,.72,.13);
    if (n < .76) return vec3(.42,.34,.96);
    if (n < .9) return vec3(.16,.82,.55);
    return vec3(.95);
  }

  vec3 fly() {
    float side = seed.x < .5 ? -1. : 1.;
    float shot = fract(seed.x * 2.);
    vec4 odd = fract(seed * vec4(37., 53., 71., 97.));
    float t = max(0., age - shot * .5 - (odd.x > .5 ? .6 : 0.));
    float drag = mix(1.5, 2.6, odd.z);
    float glide = (1. - exp(-drag * t)) / drag;
    vec2 push = vec2(-side * mix(.4, 4.6, seed.y * seed.y * .6 + odd.y * .4), mix(2.4, 5.9, seed.w)) * reach.yy * vec2(max(1., reach.x / reach.y * .62), 1.);
    float fall = reach.y * mix(.2, .5, odd.w) * max(0., t - .35);
    vec2 p = vec2(side * reach.x * 1.04, -reach.y * .9) + push * glide - vec2(0., fall);
    p.x += reach.y * .05 * sin(t * mix(2., 4., seed.y) + seed.x * 40.) * min(1., t);
    float depth = reach.y * (odd.z * 1.9 - .8);
    vec3 centre = middle + right * p.x + up * p.y + back * depth;
    float landed = smoothstep(.12, 0., centre.y);
    centre.y = max(centre.y, .006 + .012 * seed.w);

    float spin = (t * mix(4., 9., seed.z) + seed.w * 6.28) * (1. - landed);
    float turn = seed.y * 6.28 + t * (1. - landed) * 1.6;
    vec3 along = normalize(vec3(cos(turn), .35 * sin(spin * .7), sin(turn)));
    vec3 across = normalize(cross(along, vec3(sin(spin) * sin(turn), cos(spin), -sin(spin) * cos(turn))));
    along.y *= 1. - landed;
    across.y *= 1. - landed;
    float size = reach.y * mix(.026, .046, seed.w);
    vec3 normal = normalize(cross(along, across));
    float shine = .56 + .5 * abs(normal.y) + .3 * pow(abs(dot(normal, back)), 6.);
    float visible = step(.0001, t) * (1. - smoothstep(5.9, 6.9, age - seed.y * .3 + .3));
    tint = vec4(colour(seed.z) * shine, visible);
    return centre + along * position.x * size + across * position.y * size * mix(.45, 1., seed.x);
  }`

export const confetti = (camera, subject) => papers(900, frameOf(camera, subject), flight)
