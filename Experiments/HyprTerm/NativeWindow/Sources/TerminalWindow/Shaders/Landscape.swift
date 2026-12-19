extension ShaderSource {
  static let landscape = """
    float3 fireflies(Scene s) {
        float2 p = s.p;
        float t = s.t * 0.26;
        float mist = fbm(p*float2(2.5,4)+float2(-t*0.1,2.1));
        float3 c = float3(0.01,0.023,0.062) + float3(0.04,0.136,0.098)*mist;
        c += float3(0.037,0.079,0.027)*exp(-6*abs(p.y+0.12));
        for (int i=0; i<3; ++i) {
            float z = float(i);
            float2 g = p*(12.0-z*3.1)+float2(47.3*z,8.2);
            float2 cell = floor(g);
            float seed = hash(cell);
            float2 q = fract(g) - 0.5;
            float phase = seed*48.7;
            q -= 0.24 * float2(sin(t+phase), cos(t*0.79+phase)) + (random2(cell+3.0)-0.5)*0.22;
            float r = length(q);
            float pulse = 0.28 + 0.72*sq(0.5+0.5*sin(t*2.7+phase));
            float body = exp(-sq(r/0.031));
            float halo = exp(-r*12.0);
            float3 tint = mix(float3(0.55,0.95,0.28),float3(1.0,0.59,0.09),seed);
            c += tint * pulse * (body+halo*s.k.y) * step(seed, s.k.x*0.57)*(0.58+0.20*z);
        }
        float blade = fract(p.x*145.0);
        float h = hash(float2(floor(p.x*145.0), 7.8))*0.13;
        c *= 1.0-0.65*smoothstep(0.47-h,0.48-h,-p.y)*line(blade-0.5,0.21,0.25);
        return c;
    }

    float3 contours(Scene s) {
        float2 q = s.p*1.94;
        float t = s.t * 0.041;
        float elevation = fbm(q+float2(0.53*noise(q+2.7+t),t));
        float lod = elevation / s.k.x;
        float d = abs(fract(lod+0.5)-0.5);
        float major = 1.0 - step(0.5, fmod(floor(lod+0.5), 4.0));
        float aa = clamp(fwidth(lod)*0.62, 0.008, 0.36);
        float ink = line(d,s.k.y*(1.0+major*0.58),aa);
        float3 tint = mix(float3(0.035,0.53,0.55),float3(0.99,0.66,0.29),major);
        return float3(0.019,0.03,0.054) + float3(0.025,0.102,0.13)*elevation
             + tint * ink * (0.32+0.13*major);
    }

    float3 silk(Scene s) {
        float t = s.t*0.16;
        float2 p = rot(s.p,0.45);
        float u = p.y + 0.17*sin(3.2*p.x+t) + 0.06*cos(4.0*p.y-2.0*p.x-t);
        float a = u*6.28*s.k.x + 2.45*sin(5*p.x+2.4*p.y+t);
        float h = 0.5+0.5*cos(a);
        float gleam = pow(h,8.0) * (0.44+0.56*sq(cos(p.x*4.2+t)));
        float3 tint = mix(float3(0.35,0.062,0.35),float3(0.12,0.34,0.8),smoothstep(-0.75,0.62,u));
        return float3(0.025,0.015,0.045) + tint * (0.08+0.32*h) +
               mix(tint,float3(0.98,0.75,0.53),0.42) * gleam*s.k.y*0.54;
    }

    float3 scene(Scene s) {
        if (s.mode == 0) return fireflies(s);
        if (s.mode == 1) return contours(s);
        return silk(s);
    }
    """
}
