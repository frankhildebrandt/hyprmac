extension ShaderSource {
  static let cinema = """
    float3 projector(Scene s) {
        float2 p = rot(s.p + float2(0.79,-0.23),0.29);
        float t = s.t*0.153;
        float x = max(p.x,0.001);
        float angle = p.y/(0.024+x);
        float cone = fill(abs(angle)-s.k.x,0.035)*smoothstep(-0.02,0.04,p.x);
        float fan = 0.63+0.35*noise(float2(angle*29.0+t,0.4*t));
        float haze = fbm(s.p*float2(2.4,4)+float2(-t,0));
        float3 c = float3(0.011,0.021,0.039) * (1.0+haze);
        float3 warm = float3(0.94,0.73,0.45);
        float light = cone*fan*(0.39+0.47*haze)*exp(-1.25*x);
        c += warm * (light + 0.16*exp(-2.6*x-5.0*abs(angle)));
        c += float3(0.94,0.84,0.71) * exp(-28.0*length(p));
        for (int i=0;i<3;++i) {
            float z = float(i);
            float2 g = s.p*(42.0-15.0*z)+float2(1.7,-0.89)*t*(z+0.9)+11*z;
            float2 cell = floor(g);
            float seed = hash(cell);
            float2 particle = 0.18 + 0.64*random2(cell+37.5)+0.12*sin(2*t+cell.yx);
            float r = length(fract(g)-particle);
            float alpha = exp(-sq(r/(0.036+0.031*seed)))*step(seed,0.43*s.k.y);
            c += warm * alpha * cone * (0.32+0.32*seed);
        }
        return c;
    }

    float3 cathode(Scene s) {
        float2 p = s.p*float2(2.0/s.aspect,2.0);
        float2 uv = p*(1+s.k.x*p.yx*p.yx);
        float edge = box(uv,float2(0.963,0.94));
        float d = dot(p,p);
        float t = s.t*0.089;
        float phase = fract(uv.y*0.36+t+0.58)-0.5;
        float glow = (0.45*exp(-sq(phase*10.0))+0.19*exp(-sq(phase*24.0)))*s.k.y;
        float scan = sin(uv.y*435.0);
        float lines = 1.0-0.18*(1.0+scan)*(1.0-smoothstep(0.002,0.006,s.px));
        float glass = exp(-sq((uv.y-0.52+0.27*uv.x)*5.5)) * (0.34+0.24*cos(p.x*3.0));
        float grain = hash(floor(p*340.0)+floor(3*t));
        float3 rgb = float3(0.29,0.71,0.95) * (0.173+glow+grain*0.054) * lines;
        rgb += float3(0.14,0.18,0.26)*glass;
        rgb += 0.092*exp(-sq((edge+0.037)*29.0));
        return mix(float3(0.009,0.018,0.026), rgb*exp(-0.55*d),fill(edge,0.021));
    }

    float3 tapeColors(float2 p, float t) {
        float field = noise(float2(2.5*p.x+0.15*t,8*p.y));
        float folds = noise(float2(p.x*1.1-t*0.32,p.y*47));
        float3 c = mix(float3(0.053,0.024,0.117),float3(0.36,0.084,0.21),field*folds);
        float3 aqua = float3(0.026,0.27,0.35);
        return mix(c,aqua,smoothstep(0.28,0.74,field-folds*0.19));
    }

    float3 tape(Scene s) {
        float t = s.t*0.15;
        float2 p = s.p;
        float d = fract(p.y*0.62-t*0.37+0.47)-0.5;
        float fault = exp(-sq(d*17.0));
        float row = floor(p.y*249.0);
        float drift = noise(float2(row*0.3,t*2));
        p.x += s.k.x*(0.04+1.12*fault)*(drift-0.41);
        float2 shift = float2(s.k.y*(1+14.0*fault),0);
        float3 c = tapeColors(p,t);
        c.r = tapeColors(p+shift,t).r;
        c.b = tapeColors(p-shift,t).b;
        float carrier = hash(float2(floor(p.x*55),row+floor(t*2)));
        c += float3(0.44,0.61,0.81)*s.k.x*step(0.77,carrier)*fault*(0.4+drift);
        return c*(0.76+0.39*drift) + float3(0.46,0.14,0.02)*sq(max(0.0,noise(p*float2(2,20)+t)-0.54));
    }

    float3 anamorphic(Scene s) {
        float2 p = s.p;
        float t = s.t*0.061;
        float3 c = float3(0.019,0.024,0.071) + float3(0.031,0.049,0.139)*exp(-4*abs(p.y));
        for (int i=0;i<3;++i) {
            float z = float(i);
            float2 g = p*(13-4*z)+float2(t*(1+0.21*z),sin(t+z)*0.3)+z*15.3;
            float2 cell = floor(g);
            float2 q = fract(g) - (0.25+0.5*random2(cell));
            q.y /= s.k.y;
            float seed = hash(cell+4);
            float r = length(q);
            float radius = 0.04+0.097*seed;
            float bokeh = 0.27*fill(r-radius,0.027)+0.089*exp(-sq((r-radius)/0.028));
            float3 hue = mix(float3(1,0.39,0.16),float3(0.12,0.43,0.98),step(0.45,seed));
            c += hue*bokeh*exp(-5*abs(p.y))*smoothstep(0.3,0.74,hash(cell-2));
        }
        for (int j=0;j<5;++j) {
            float f = float(j);
            float2 source = float2(0.69*sin(t*0.8+1.31*f),0.24*cos(f*8.13+0.5*t));
            float2 q = p-source;
            float streak = exp(-sq(q.y/0.0043)-sq(q.x/s.k.x));
            float glare = exp(-29*length(q)) + 0.45*exp(-9*length(q));
            c += float3(0.127,0.37,0.9) * (streak*0.57+glare*0.57);
            c += float3(0.63,0.72,0.92)*exp(-sq(length(q)/0.008));
        }
        return c;
    }

    float3 burningFilm(Scene s) {
        float t = s.t*0.15;
        float2 p = s.p;
        float2 q = p*2.7 + 0.35*float2(noise(p*9+t),noise(p*10.1-t));
        float edge = fbm(q*1.32+t*0.07) + 0.055*noise(36*p+t) - 0.15*p.x;
        float threshold = 0.144+s.k.y*(0.71+0.27*sin(t));
        float d = edge-threshold;
        float2 g = p*55;
        float bubbles = length(fract(g)-0.20-0.6*random2(floor(g)));
        float halo = exp(-19*abs(d));
        float3 film = float3(0.139,0.087,0.058)*(0.66+0.69*noise(q));
        float2 hole = float2(abs(p.x)-0.713,fract(11*p.y+t)-0.5);
        float perforation = fill(box(hole*float2(10,1),float2(0.24,0.27)),0.027);
        float3 c = mix(float3(0.012,0.004,0.003),film*(1.0-0.94*perforation),smoothstep(0,0.02,d));
        c += float3(1,0.16,0.017)*s.k.x*halo*(0.8+0.43*sin(34*bubbles));
        c += float3(1,0.81,0.38)*s.k.x*exp(-142*abs(d));
        return c;
    }

    float3 scene(Scene s) {
        if (s.mode==0) return projector(s);
        if (s.mode==1) return cathode(s);
        if (s.mode==2) return tape(s);
        if (s.mode==3) return anamorphic(s);
        return burningFilm(s);
    }
    """
}
