/** A deterministic, shallow-focus wave lifts the old background into a dark, grid-free stage. */
export const dissolve = `
  float hash(vec2 p) {
    vec3 n = fract(p.xyx * vec3(.1031, .1030, .0973));
    n += dot(n, n.yzx + 33.33);
    return fract((n.x + n.y) * n.z);
  }

  float cloud(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(3.-2.*f);
    return mix(mix(hash(i), hash(i+vec2(1.,0.)), f.x),
               mix(hash(i+vec2(0.,1.)), hash(i+1.), f.x), f.y);
  }

  vec3 darkStage() {
    vec2 p = (screen - vec2(.5,.46)) * vec2(aspect,1.);
    float softbox = exp(-dot(p,p) * 4.);
    return vec3(.0014,.006,.018) + softbox * vec3(.004,.033,.062);
  }

  float motes(vec2 p, float t, float count, vec2 drift, float radius) {
    vec2 field = (p - t*drift) * count;
    vec2 cell = floor(field);
    vec2 seed = vec2(hash(cell),hash(cell+53.16));
    vec2 q = fract(field) - .21 - .58*seed;
    float intensity = hash(cell-14.91);
    float r = radius * (.39 + .61*intensity);
    vec2 axis = normalize(drift);
    float streak = min(.085, length(drift)*count*.012);
    float d = length(q - axis * clamp(dot(axis,q),-streak,streak));
    float pixel = .72 * fwidth(field.x);
    float core = 1. - smoothstep(max(0., r - pixel), r + pixel, d);
    float halo = exp(-6.*d/r) + .17*exp(-1.3*d/r);
    return (core + halo) * smoothstep(.57, .995, intensity) * (.66+.34*sin(t*9.+seed.y*18.));
  }

  vec4 dissolveOut(float t, out float defocus) {
    vec2 p = (screen-.5) * vec2(aspect,1.);
    vec2 breeze = vec2(.063*sin(5.*p.y - t*2.7), .042*sin(4.*p.x + t*2.1));
    vec2 uv = p + breeze;
    float wind = cloud(uv * vec2(2.4,3.8) - vec2(.25,.34)*t);
    vec2 warp = uv + vec2(.048, .12) * (wind - .5);
    float folds = cloud(warp * vec2(6.7, 11.) + vec2(.28,-.85)*t) - .5;
    float threads = cloud(warp * vec2(29., 39.) - vec2(.52,1.1)*t) - .5;
    float dust = cloud(warp*119. - vec2(.4,2.4)*t) - .5;
    float curve = .57*(1.-screen.y) + .135*screen.x + .21*sin(3.14*screen.x);
    float front = t*1.45 - .245 - curve + .26*(wind-.5) + .147*folds;
    float edge = front + .091*threads + .052*dust;
    float breath = smoothstep(0.,.12,t) * (1.-smoothstep(.76,1.,t));
    float retire = smoothstep(.78,.93,t);
    float veil = smoothstep(-.16,.19,front);
    float fracture = smoothstep(-.043,.05,edge);
    float alpha = mix((veil*.35 + fracture*.65)*smoothstep(0.,.085,t),1.,retire);
    defocus = smoothstep(-.315,.1,front) * smoothstep(0.,.27,t);
    vec3 gold = vec3(1.,.55,.18);
    vec3 ice = vec3(.12,.68,1.);
    vec3 tint = mix(gold,ice,smoothstep(-.03,.12,front+.05*threads));
    float light = .28*exp(-abs(front)*10.) + .69*exp(-abs(edge-.018)*67.);
    float trail = smoothstep(-.072,.073,front) * (1.-smoothstep(.1,.57,front));
    vec2 flow = p + breeze*.16;
    float fine = motes(flow,t,109.,vec2(-.013,.028),.094);
    float flecks = motes(flow*.9,t,52.,vec2(-.051,.082),.074);
    float soft = motes(p,t,14.,vec2(-.078,.176),.113);
    vec3 debris = tint*(.75*fine + 1.47*flecks) + mix(gold,ice,wind)*.14*soft;
    float strands = smoothstep(.44,.9,wind + .49*folds + .18*threads);
    vec3 scattering = tint * light + (debris*(.44+strands) + ice*(.024*wind+.11*strands)) * trail;
    return vec4(darkStage() + scattering * breath, alpha);
  }`
