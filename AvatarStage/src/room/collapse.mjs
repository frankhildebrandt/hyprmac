/**
 * The last surroundings fall apart into the tiles of the holodeck grid, from the bottom to the top. Tiles of
 * the wall drop, tiles of the floor shrink into the dark. Expects surface, axes and hash of the grid.
 */
export const collapse = `
  uniform sampler2D picture;
  /** The camera of the moment in which the picture was taken. */
  uniform mat4 view;
  /** Share of the fall, or -1. */
  uniform float fall;

  vec3 ruinAt(vec3 point) {
    vec4 place = view * vec4(point, 1.);
    vec2 spot = clamp(place.xy / place.w * .5 + .5, .001, .999);
    return sRGBTransferEOTF(textureLod(picture, spot, 0.)).rgb;
  }

  /** The picture of a tile. It glows at its edges and flickers out. q runs from -.5 to .5. */
  vec4 tile(vec3 source, vec2 q, float seed, float age, float crack) {
    float rim = smoothstep(.40, .5, max(abs(q.x), abs(q.y)));
    float gone = smoothstep(.16, .36, age + .05 * sin(fall * 190. + seed * 40.) * step(.04, age));
    vec3 colour = mix(ruinAt(source), cyan * .55, .55 * smoothstep(0., .3, age));
    colour += cyan * rim * (.75 * crack + .9 * smoothstep(0., .05, age));
    return vec4(colour, 1. - gone);
  }

  vec2 turned(vec2 q, float angle) {
    return vec2(cos(angle) * q.x - sin(angle) * q.y, sin(angle) * q.x + cos(angle) * q.y);
  }

  /** The nearest tile of the column that passes this place on its way down. It tilts and grows smaller. */
  vec4 wallTile(vec2 p, vec3 point, vec2 side) {
    float column = floor(p.x);
    for (int i = 0; i < 12; ++i) {
      float row = floor(p.y) + float(i);
      float seed = hash(vec2(column, row) + 3.7);
      float start = .05 + .035 * min(row, 10.) + .24 * seed;
      float age = max(0., fall - start);
      float drop = 24. * age * age;
      vec2 place = vec2(p.x - column, p.y + drop - row) - .5;
      vec2 q = turned(place, (seed - .5) * 9. * age) / (1. - .45 * smoothstep(0., .3, age));
      if (max(abs(q.x), abs(q.y)) > .5) continue;
      vec2 back = .5 * (q - place + vec2(0., drop));
      vec3 source = point + vec3(side.x * back.x, back.y, side.y * back.x);
      return tile(source, q, seed, age, smoothstep(start - .12, start, fall));
    }
    return vec4(0.);
  }

  vec4 floorTile(vec2 p, vec3 point, vec2 side, vec2 facing) {
    vec2 cell = floor(p), q = p - cell - .5;
    float seed = hash(cell + 9.1);
    float start = .08 + .5 * seed;
    float age = max(0., fall - start);
    float size = 1. - smoothstep(0., .34, age);
    vec2 inner = q / max(.001, size);
    if (max(abs(inner.x), abs(inner.y)) > .5) return vec4(0.);
    vec2 back = .5 * (inner - q);
    vec3 source = point + vec3(side.x * back.x + facing.x * back.y, 0., side.y * back.x + facing.y * back.y);
    return tile(source, inner, seed, age, smoothstep(start - .12, start, fall));
  }

  /** What is left of the last surroundings in front of the holodeck. */
  vec4 ruins() {
    vec2 facing, side;
    axes(facing, side);
    vec3 point;
    vec2 p = surface(point) * 2.;
    return point.y > .001 ? wallTile(p, point, side) : floorTile(p, point, side, facing);
  }`
