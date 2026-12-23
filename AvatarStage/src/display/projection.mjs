/** Two independent fronts intersect. Closing can only take away what opening has revealed. */
export const projections = { unfold: 0, scan: 1, tiles: 2, line: 3 }

export const projection = `
  uniform float style, reveal, retire;
  uniform vec3 tint;

  /** A fine luminous seam, with a much fainter pool of light around it. */
  vec4 front(vec4 colour, float distance, float light) {
    float seam = exp(-abs(distance) * 145.) + .19 * exp(-abs(distance) * 31.);
    float edge = min(1., seam * light);
    colour.rgb = mix(colour.rgb, tint * 1.65 + .16, edge);
    colour.a = max(colour.a, edge * .8) * smoothstep(-.032, .022, distance);
    return colour;
  }

  /** The rippling wave starts at the edge nearest the figure. */
  float unfold(vec2 uv, float t) {
    vec2 seed = (uv - origin) * vec2(1.7, 1.);
    float wave = length(seed) / length(max(origin, 1. - origin) * vec2(1.7, 1.));
    float ripple = sin(seed.x*8. - seed.y*4. + t*2.) * .044
      + sin(19.*seed.y + 4.*sin(4.2*seed.x) + t*3.) * .022
      + sin(45.*seed.y + 23.*seed.x + t*5.) * .004;
    return t * 1.23 - .115 - wave + ripple;
  }

  /** Neighbouring groups of four panes join around a diagonal wave. */
  float tiles(vec2 uv, float t) {
    vec2 grid = uv * vec2(16., 10.);
    vec2 cell = floor(grid), group = floor(cell * .5);
    float delay = dot(group, vec2(.052, .06)) + .13 * mod(3.*group.x + 2.*group.y, 5.) / 4.;
    vec2 d = abs(fract(grid) - .5);
    return (smoothstep(delay, delay + .25, t) * .78 - .14 - max(d.x, d.y)) * .24;
  }

  vec4 openGlass(vec4 colour, vec2 uv, float t) {
    if (t >= 1.) return colour;
    float light = 1. - smoothstep(.8, 1., t);
    vec2 p = abs(uv - .5);
    float d;
    if (style < .5) {
      d = unfold(uv, t);
    } else if (style < 1.5) {
      d = 1.14*t - .07 - uv.y;
      float rows = pow(.5 + .5*cos(uv.y * 201.062), 5.);
      colour.rgb += tint * rows * light * .48 * exp(-abs(d) * 11.);
    } else if (style < 2.5) {
      d = tiles(uv, t);
    } else {
      float width = .59 * smoothstep(0., .34, t);
      float height = .57 * smoothstep(.27, 1., t);
      d = min(width - p.x, height - p.y);
      float line = exp(-p.y * 175.) * smoothstep(-.025, .02, width - p.x);
      float glow = line * (1. - smoothstep(.27, .47, t));
      colour.rgb = mix(colour.rgb, tint * 1.9 + .2, glow);
      colour.a = max(colour.a, glow);
    }
    return front(colour, d, light);
  }

  /** Gather into a descending line, pinch to a point, shed columns or part in ribbons. */
  vec4 closeGlass(vec4 colour, vec2 uv, float t) {
    vec2 p = abs(uv - .5);
    float d;
    if (style < .5) {
      float y = .5 * (1. - smoothstep(.53, 1., t));
      d = min(.56 - abs(uv.y - y) - .56*smoothstep(0., .72, t),
        .56 - p.x - .62*smoothstep(.58, 1., t));
    } else if (style < 1.5) {
      d = .76 - length(p) - .82*t;
    } else if (style < 2.5) {
      float column = floor(uv.x * 16.);
      d = .76 + .31*uv.x + .14*mod(column, 3.) - uv.y*.69 - t*1.41;
    } else {
      float band = floor(uv.y * 12.);
      d = .56 - p.x - .85*t + .11*mod(band, 2.) + .12*p.y;
    }
    float light = smoothstep(0., .15, t) * (1. - smoothstep(.8, 1., t));
    vec4 result = front(colour, d, light);
    result.a = min(result.a, colour.a);
    return result;
  }

  vec4 projectGlass(vec4 colour) {
    if (reveal >= .8 && retire <= .18) return colour;
    float start = smoothstep(.12, .8, reveal);
    float end = smoothstep(.18, .84, retire);
    colour = openGlass(colour, v, start);
    if (end > 0.) colour = closeGlass(colour, v, end);
    colour.a *= smoothstep(.12, .19, reveal) * (1. - smoothstep(.74, .84, retire));
    return colour;
  }
`
