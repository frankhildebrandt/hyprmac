enum ShaderSource {
  static let common = """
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

    struct Scene {
        float2 uv;       // top left to bottom right
        float2 p;        // centered in units of height, y up
        float t;
        float2 k;
        float zoom;
        float aspect;
        float px;
        uint mode;
        uint4 palette;
    };

    float2 rot(float2 p, float a) {
        float s = sin(a), c = cos(a);
        return float2(c*p.x-s*p.y, s*p.x+c*p.y);
    }

    float2 random2(float2 p) {
        return float2(hash(p), hash(p + float2(37.1, 17.9)));
    }

    float fbm(float2 p) {
        float f = 0, amp = 0.53;
        for (int i=0; i<4; ++i) {
            f += amp * noise(p);
            p = rot(p, 0.73) * 2.08 + 9.2;
            amp *= 0.5;
        }
        return f;
    }

    float3 spectrum(float hue) {
        return 0.53 + 0.47 * cos(6.2831853 * (hue + float3(0, -0.33333, 0.33333)));
    }

    float line(float d, float halfWidth, float px) {
        return 1.0 - smoothstep(max(0.0, halfWidth - px), halfWidth + px, abs(d));
    }

    float segment(float2 p, float2 a, float2 b) {
        float2 v = b - a;
        return length(p - a - v * saturate(dot(p-a, v) / max(dot(v,v), 0.000001)));
    }

    float sq(float x) { return x * x; }

    float box(float2 p, float2 size) {
        float2 q = abs(p) - size;
        return length(max(q, 0.0)) + min(0.0, max(q.x, q.y));
    }

    float fill(float distance, float aa) {
        return 1.0 - smoothstep(-aa, aa, distance);
    }

    // Return the distance to the nearest point, boundary contrast and cell tint.
    float3 cells(float2 p) {
        float2 id = floor(p);
        float2 q = fract(p);
        float a = 9, b = 9, tint = 0;
        for (int j=-1;j<=1;++j) {
            for (int i=-1;i<=1;++i) {
                float2 offset = float2(i,j);
                float2 point = 0.12 + 0.76*random2(id+offset);
                float2 d = q-offset-point;
                float r = dot(d,d);
                if (r<a) {
                    b = a;
                    a = r;
                    tint = point.x;
                } else {
                    b = min(b,r);
                }
            }
        }
        return float3(sqrt(a),sqrt(b)-sqrt(a),tint);
    }
    """

  static let fragment = """
    fragment float4 backdrop(float4 position [[position]], constant float4& frame [[buffer(0)]],
                             constant uint4& palette [[buffer(1)]],
                             constant float4& controls [[buffer(2)]],
                             constant uint& mode [[buffer(3)]],
                             constant float3& base [[buffer(4)]]) {
        if (frame.w <= 0) return float4(base, 1.0);
        float2 uv = position.xy / frame.xy;
        float aspect = frame.x / frame.y;
        float2 p = (uv - 0.5) * float2(aspect, -1.0) / controls.y;
        Scene s = {uv, p, frame.z, controls.zw, controls.y, aspect,
                   1.0 / (frame.y * controls.y), mode, palette};
        return float4(mix(base, saturate(scene(s)), frame.w), 1.0);
    }
    """
}
