extension ShaderSource {
  static let harmonograph = """
    // Sample the damped pendulum and its tangent once per interval.
    float4 knot(float x, float t, float ratio, float stepSize) {
        float2 phase = float2(x+t,x*ratio-0.81*t);
        float2 extra = float2(2.07*x+0.4*t,1.64*x+t+1.57079633);
        float2 size = float2(0.53,0.348);
        float2 p = size*sin(phase) + 0.084*sin(extra);
        float2 velocity = size*float2(1,ratio)*cos(phase)+0.084*float2(2.07,1.64)*cos(extra);
        return float4(p,stepSize*(velocity-0.024*p))*exp(-x*0.024);
    }

    // Refine the closest point on a cubic Hermite arc, seeded by its chord.
    float2 traceDistance(float2 p, float4 start, float4 end) {
        float2 a = p-start.xy, v = end.xy-start.xy;
        float2 b = 3*v-2*start.zw-end.zw;
        float2 c = start.zw+end.zw-2*v;
        float u = saturate(dot(a,v)/max(dot(v,v),1e-10));
        for (int i=0;i<3;i++) {
            float2 offset = a-u*(start.zw+u*(b+u*c));
            float2 tangent = start.zw+u*(2*b+3*u*c);
            u = saturate(u+dot(offset,tangent)/max(dot(tangent,tangent),1e-10));
        }
        return float2(length(a-u*(start.zw+u*(b+u*c))),u);
    }

    float3 harmonograph(Scene s) {
        float2 p = rot(s.p,0.24*sin(s.t*0.064));
        float3 c = float3(0.014,0.019,0.027);
        if (abs(p.x)>0.68 || abs(p.y)>0.51) return c;
        float t = s.t*0.108;
        constexpr float stepSize = 12.5663706/64;
        float4 a = knot(0,t,s.k.x,stepSize);
        float intensity = 0;
        for (int i=1;i<=64;++i) {
            float x = stepSize*float(i);
            float4 b = knot(x,t,s.k.x,stepSize);
            float2 bound = 0.5*abs(a.xy-b.xy)+0.087;
            if (all(abs(p-0.5*(a.xy+b.xy))<bound)) {
                float2 hit = traceDistance(p,a,b);
                float ink = exp(-0.27*s.k.y*(x-(1-hit.y)*stepSize));
                float glow = line(hit.x,0.0012,s.px)+0.32*exp(-91*hit.x);
                intensity = max(intensity,glow*ink);
            }
            a = b;
        }
        return c+float3(0.93,0.76,0.51)*intensity;
    }
    """
}
