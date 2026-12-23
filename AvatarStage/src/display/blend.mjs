/** Sample two slides on one glass. Each keeps its shape while the glass changes its own. */
export const effects = { dissolve: 0, cut: 0, wipe: 1, slide: 2 }

export const blend = `
  uniform sampler2D slide, outgoing;
  uniform vec3 view, oldView;
  uniform vec2 ratios;
  uniform float fraction, effect;

  vec3 picture(sampler2D source, vec2 uv, vec3 area, float ratio) {
    vec2 p = (uv - .5) * max(vec2(1.), vec2(ratio, 1. / ratio)) + .5;
    vec2 texel = area.xy + clamp(p, 0., 1.) * area.z;
    vec4 colour = texture2D(source, vec2(texel.x, 1. - texel.y));
    float edge = max(abs(p.x - .5), abs(p.y - .5));
    float inside = 1. - smoothstep(.499, .501, edge);
    return mix(vec3(.006,.019,.021), colour.rgb, colour.a * inside);
  }

  vec3 artwork(vec2 uv) {
    float t = fraction;
    if (t >= 1.) return picture(slide, uv, view, ratios.x);
    float amount = t, drift = 0., crest = 0.;
    if (effect > .5) {
      bool push = effect > 1.5;
      float wave = sin(uv.y * 5. + t * 3.) * .017 + sin(uv.y * 11. - t * 4.) * .005;
      float d = t * 1.28 - .14 - (push ? 1. - uv.x : uv.x + wave);
      amount = smoothstep(-.102, .102, d);
      drift = push ? .18 : 0.;
      crest = push ? 0. : exp(-abs(d) * 84.) * .16 + exp(-abs(d) * 21.) * .035;
    }
    vec3 a = picture(outgoing, uv + vec2(drift * t, 0.), oldView, ratios.y);
    vec3 b = picture(slide, uv - vec2(drift * (1. - t), 0.), view, ratios.x);
    return mix(a, b, amount) + vec3(.11,.87,1.) * crest;
  }`
