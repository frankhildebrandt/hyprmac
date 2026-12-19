extension ShaderSource {
  static let atmosphere = """
    float3 water(Scene s) {
        float2 p = s.p;
        float t = s.t * 0.23;
        float2 q = p * float2(5.1,8.0);
        float2 offset = float2(0.0);
        for (int i=0; i<5; ++i) {
            float f = float(i);
            q = rot(q, 1.23) * 1.21;
            offset += cos(q.yx+t*float2(0.9,-1.2)+cos(q*0.6-t)+offset) / (1.0+f*0.27);
            q += s.k.x * sin(q.yx * 0.7+t) + 0.17 * offset;
        }
        float caustics = exp(-3.2*abs(sin(offset.x+0.55*offset.y)));
        float shafts = pow(noise(float2(p.x*5.7+p.y*2.7+t*0.6, t*0.5)), 2.0);
        float surface = exp(-1.9*s.uv.y);
        float3 c = mix(float3(0.007,0.026,0.086),float3(0.03,0.28,0.34),surface);
        c += float3(0.018,0.095,0.125)*sin(dot(offset,float2(0.32,0.52)))*surface;
        c += float3(0.05,0.22,0.24)*shafts*(0.2+surface);
        return c + float3(0.18,0.51,0.55)*caustics*s.k.y*(0.1+surface*0.56);
    }

    float3 stars(Scene s) {
        float2 p = rot(s.p, -0.35);
        float t = s.t * 0.07;
        float band = exp(-4.3*abs(p.y - 0.07*sin(p.x*5.0)));
        float gas = fbm(p*float2(2.4,6.1)+float2(t*0.05,1));
        float3 c = float3(0.017,0.02,0.065) + band*gas*gas*float3(0.22,0.15,0.36);
        c += float3(0.08,0.14,0.3) * band * smoothstep(0.5,0.81,gas);
        for (int i=0;i<4;++i) {
            float depth = float(i);
            float2 g = p*(78.0-19.0*depth)+depth*19.7+float2(-t,0.24*t)*(0.55+depth*0.5);
            float2 cell = floor(g);
            float2 d = fract(g) - (0.18+0.64*random2(cell));
            float seed = hash(cell+31.0);
            float active = step(1.0-s.k.x*(0.06+0.24*band),seed);
            float r = (0.022+0.026*seed)*(1.3-depth*0.14);
            float core = exp(-dot(d,d)/(r*r));
            float glint = exp(-13.0*length(d)) + 0.45*exp(-72.0*min(abs(d.x),abs(d.y))-12.0*length(d));
            float intensity = (core+glint*0.53) * (0.43+0.14*depth) * active;
            float3 tint = mix(float3(0.52,0.76,1),float3(1,0.78,0.55),hash(cell+7));
            c += tint * intensity * (1.0 - 0.65*s.k.y*sq(sin(t*4.0+seed*57.0)));
        }
        return c;
    }

    float3 prism(Scene s) {
        float2 p = s.p - float2(0.12,-0.61);
        float t = s.t*0.087;
        float mist = fbm(s.p*float2(3.1,5.2)+float2(t*0.4,0));
        float r = length(p) + 0.016*sin(4*p.x+t*2.1) + (mist-0.5)*0.035;
        float d = (r - 0.78) / s.k.x;
        float3 hue = spectrum(0.38 - 0.77*d);
        hue = mix(float3(0.52),hue,s.k.y);
        float3 c = float3(0.022,0.037,0.085)+float3(0.07,0.11,0.17)*mist;
        c += hue * (0.37 * exp(-5.3*d*d) + 0.082 * exp(-0.86*d*d))*(0.48+mist);
        c += spectrum(0.3+d*0.52)*s.k.y*0.088*exp(-5.2*sq(d-1.24));
        return c + float3(0.16,0.15,0.2)*smoothstep(0.54,0.85,mist)*(0.4+s.uv.y);
    }

    float3 kaleidoscope(Scene s) {
        float t = s.t * 0.124;
        float2 p = s.p + float2(0.04*sin(t),-0.024*cos(t));
        float angle = atan2(p.y,p.x) + 0.24*sin(t);
        float r = length(p);
        float spokes = floor(s.k.x+0.5);
        float2 q = float2(r, cos(spokes*angle)*r);
        float d = 0.0;
        for (int i = 0; i < 4; ++i) {
            q = rot(q,0.68+0.05*sin(t))*1.65 + float2(0.56,-0.37);
            q += (0.18*s.k.y)*sin(2.4*q.yx+t);
            d += sin(q.x*4+q.y*2-t)*cos(q.y*3+t)*exp(-float(i)*0.57);
        }
        float a = sin(18*r+2.2*d-t*2);
        float3 color = spectrum(0.76+0.18*d+0.29*r+0.1*t);
        return float3(0.04,0.012,0.065)+color*(0.08+0.23*sq(a)+0.26*exp(-9*abs(d)));
    }

    float3 scene(Scene s) {
        if (s.mode == 0) return water(s);
        if (s.mode == 1) return stars(s);
        if (s.mode == 2) return prism(s);
        return kaleidoscope(s);
    }
    """
}
