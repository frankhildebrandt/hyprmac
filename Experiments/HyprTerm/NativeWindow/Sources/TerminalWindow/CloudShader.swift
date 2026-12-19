extension ShaderSource {
  static let clouds = """
    float billows(float2 p) {
        const float2x2 rotate = float2x2(float2(1.63, 1.26), float2(-1.26, 1.63));
        float density = 0, weight = 0.55;
        for (int i = 0; i < 7; ++i) {
            density += weight * (abs(noise(p) * 2 - 1) - 0.32);
            p = rotate * p + 7.3;
            weight *= 0.50;
        }
        return density;
    }

    float3 rgb(uint color) {
        return float3((color >> 16) & 255, (color >> 8) & 255, color & 255) / 255.0;
    }

    float3 bank(float3 sky, float2 p, float depth, float2 seed, uint4 palette, float radiance, uint mode, float t) {
        if (depth <= -0.46) return sky;
        float2 q = p * 3.6 + seed;
        q += 0.29 * float2(noise(q + 5.3), noise(q + 8.3));
        float n = billows(q);
        float h = depth + n * 0.53;
        float light = clamp(0.55 + 3.0 * (n - billows(q + float2(0.09, -0.18))), 0.0, 1.0);
        float3 tint = mix(rgb(palette.z), rgb(palette.w), light * light) * radiance;
        if (mode == 1) {
            float hue = 0.86 + p.x * 0.39 + 0.08 * n + seed.x * 0.2 + t * 0.016;
            tint = mix(spectrum(hue), float3(1), 0.14 * light) * (0.65 + 0.3*light) * radiance;
        } else if (mode == 2) {
            float dusk = smoothstep(0.25, 1.0, sin(p.x*3.4 - 0.05*t + seed.x*1.6)*0.5+0.5);
            tint = mix(tint, float3(0.72, 0.13, 0.68) * radiance, 0.92*dusk);
        }
        float glow = exp(-9.0 * abs(h));
        float3 body = mix(rgb(palette.x), tint, glow * (0.54 + 0.46 * light));
        float3 edge = mix(sky + tint * glow * 0.4, body, smoothstep(-0.02, 0.025, h));
        return mix(sky, edge, smoothstep(-0.46, -0.30, depth));
    }

    float3 scene(Scene s) {
        float2 uv = s.uv;
        uint4 palette = s.palette;
        float2 p = uv * float2(s.aspect, 1.0);
        float right = (1.0 - uv.x) * s.aspect;
        float height = uv.y - 0.79 + 0.42 * exp(-2.8 * right * right)
                     + 0.11 * exp(-5.0 * p.x * p.x);
        float3 sky = mix(0.01 + 0.5 * rgb(palette.x), rgb(palette.y), uv.y);
        float phase = fmod(s.t, 256.0) * (M_PI_F / 128.0);
        float2 wind = float2(0.54 * sin(phase), 0.15 * (cos(phase) - 1));
        p /= s.zoom;
        height += (s.k.x - 0.5) * 0.50;
        float3 color = bank(sky, p, height, float2(7.7, 18.3) - wind, palette, s.k.y, s.mode, s.t);
        color = bank(color, p, height - 0.19, float2(2.2, 6.7) - 1.4 * wind, palette, s.k.y, s.mode, s.t);
        color = bank(color, p, height - 0.36, float2(15.7, 2.4) - 1.9 * wind, palette, s.k.y, s.mode, s.t);
        return color;
    }
    """
}
