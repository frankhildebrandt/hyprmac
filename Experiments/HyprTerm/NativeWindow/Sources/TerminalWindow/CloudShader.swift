extension BackgroundPipeline {
  static let source = """
    #include <metal_stdlib>
    using namespace metal;

    vertex float4 triangle(uint id [[vertex_id]]) {
        constexpr float2 corners[] = {{-1, -1}, {3, -1}, {-1, 3}};
        return float4(corners[id], 0, 1);
    }

    float hash(float2 point) {
        float3 v = fract(point.xyx * float3(0.1031, 0.1030, 0.0973));
        v += dot(v, v.yzx + 33.33);
        return fract((v.x + v.y) * v.z);
    }

    float noise(float2 point) {
        float2 i = floor(point);
        float2 f = smoothstep(0.0, 1.0, fract(point));
        float a = mix(hash(i), hash(i + float2(1, 0)), f.x);
        float b = mix(hash(i + float2(0, 1)), hash(i + 1), f.x);
        return mix(a, b, f.y);
    }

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

    float3 bank(float3 sky, float2 p, float depth, float2 seed, uint4 palette, float radiance) {
        if (depth <= -0.46) return sky;
        float2 q = p * 3.6 + seed;
        q += 0.29 * float2(noise(q + 5.3), noise(q + 8.3));
        float n = billows(q);
        float h = depth + n * 0.53;
        float light = clamp(0.55 + 3.0 * (n - billows(q + float2(0.09, -0.18))), 0.0, 1.0);
        float3 tint = mix(rgb(palette.z), rgb(palette.w), light * light) * radiance;
        float glow = exp(-9.0 * abs(h));
        float3 body = mix(rgb(palette.x), tint, glow * (0.54 + 0.46 * light));
        float3 edge = mix(sky + tint * glow * 0.4, body, smoothstep(-0.02, 0.025, h));
        return mix(sky, edge, smoothstep(-0.46, -0.30, depth));
    }

    fragment float4 clouds(float4 position [[position]], constant float4& frame [[buffer(0)]],
                           constant uint4& palette [[buffer(1)]],
                           constant float4& controls [[buffer(2)]]) {
        const float3 base = float3(22, 24, 29) / 255.0;
        if (frame.w <= 0) return float4(base, 1.0);
        float2 uv = position.xy / frame.xy;
        float2 p = uv * float2(frame.x / frame.y, 1.0);
        float right = (1.0 - uv.x) * frame.x / frame.y;
        float height = uv.y - 0.79 + 0.42 * exp(-2.8 * right * right)
                     + 0.11 * exp(-5.0 * p.x * p.x);
        float3 sky = mix(0.01 + 0.5 * rgb(palette.x), rgb(palette.y), uv.y);
        float phase = fmod(frame.z, 256.0) * (M_PI_F / 128.0);
        float2 wind = float2(0.54 * sin(phase), 0.15 * (cos(phase) - 1));
        p /= controls.y;
        height += (controls.z - 0.5) * 0.50;
        float3 color = bank(sky, p, height, float2(7.7, 18.3) - wind, palette, controls.w);
        color = bank(color, p, height - 0.19, float2(2.2, 6.7) - 1.4 * wind, palette, controls.w);
        color = bank(color, p, height - 0.36, float2(15.7, 2.4) - 1.9 * wind, palette, controls.w);
        return float4(mix(base, saturate(color), frame.w), 1.0);
    }
    """
}
