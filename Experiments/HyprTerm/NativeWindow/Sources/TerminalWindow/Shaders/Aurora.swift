extension ShaderSource {
  static let aurora = """
    float3 scene(Scene s) {
        float2 p = s.p;
        float t = s.t * 0.095;
        float3 lower = float3(0.06, 0.91, 0.49), upper = float3(0.34, 0.13, 0.95);
        if (s.mode == 1) { lower = float3(0.11, 0.78, 0.99); upper = float3(0.1, 0.24, 0.9); }
        if (s.mode == 2) { lower = float3(0.98, 0.18, 0.55); upper = float3(0.48, 0.16, 0.99); }
        if (s.mode == 3) { lower = float3(1, 0.56, 0.08); upper = float3(0.8, 0.06, 0.28); }
        float3 c = mix(float3(0.017, 0.019, 0.057), float3(0.048, 0.10, 0.18), s.uv.y);
        float2 grid = p * 91;
        float star = hash(floor(grid));
        c += 0.24 * smoothstep(0.965, 1.0, star) * exp(-48.0*dot(fract(grid)-0.5,fract(grid)-0.5));
        for (int i=0; i<3; ++i) {
            float a = float(i);
            float x = p.x + 0.07*sin(3.0*p.x + t*1.6 + a) + a*3.2;
            float sweep = 0.12*sin(x*3.3+t) + 0.042*sin(9*x-t*1.42) + 0.015*sin(22*x+t);
            float bottom = -0.22 + 0.117*a + sweep + 0.08*p.x;
            float y = p.y-bottom;
            float h = max(y, 0.0) / s.k.x;
            float u = x + 0.09*h + 0.005*sin(15*p.y-t);
            float beams = noise(float2(115*u, t-a)) * 0.7 + noise(float2(320*u-t,t)) * 0.3;
            float veil = exp(-h * 4.2) * smoothstep(-0.02, 0.018, y);
            float folds = 0.32 + 0.68*sq(0.5+0.5*sin(6.7*x-t+a));
            float rim = 0.14*exp(-abs(y)*115.0);
            float3 hue = mix(lower, upper, smoothstep(0.01, 0.55, h));
            c += hue * folds * (veil * mix(0.46, 0.12 + beams*0.79, s.k.y) + rim);
        }
        for (int j=0; j<3; ++j) {
            float mountain = -0.35 - float(j)*0.064 + 0.23*(fbm(float2(p.x*4.5,7.3*j))-0.46);
            c = mix(c, float3(0.009,0.023,0.042) * (2.1-0.6*j), smoothstep(-s.px,s.px,mountain-p.y));
        }
        return c;
    }
    """
}
