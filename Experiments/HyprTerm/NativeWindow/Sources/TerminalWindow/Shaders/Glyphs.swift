extension ShaderSource {
  static let glyphs = """
    // Assemble marks from short strokes on a three-by-four lattice.
    float glyph(float2 p, float seed, float aa) {
        float2 q = p * float2(3.2, 4.3);
        q.x *= seed < 0.5 ? -1.0 : 1.0;
        float x = floor(fract(seed*13.7)*3.0)-1.0;
        float y = floor(fract(seed*31.4)*3.0)-0.5;
        float d = segment(q, float2(x,-1.5),float2(x,y));
        d = min(d,segment(q,float2(-1,y),float2(1,y)));
        float sx = floor(fract(seed*9.7)*3.0)-1;
        if (seed<0.44) {
            d = min(d,segment(q,float2(-1,-1.5),float2(sx,0.5)));
        } else {
            d = min(d,segment(q,float2(-1,-1.5),float2(1,-1.5)));
            d = min(d,segment(q,float2(sx,0.5),float2(1,1.5)));
        }
        if (fract(seed*7.7) > 0.35) d = min(d,segment(q,float2(-1,1.5),float2(1,1.5)));
        if (fract(seed*5.7) > 0.45) d = min(d,segment(q,float2(1,0.5),float2(1,-1.5)));
        return line(d,0.132,aa);
    }

    float3 glyphRain(Scene s) {
        float3 c = float3(0.002,0.018,0.016);
        for (int i=3;i>=0;--i) {
            float z = float(i);
            float rows = 18.0+z*13.5;
            float2 grid = s.p * float2(1.40,-1)*rows+z*35.7;
            float column = floor(grid.x);
            float seed = hash(float2(column,z+7));
            grid.y += 14*seed;
            float period = 16.0 + s.k.x + 13.0*seed;
            float speed = (2.9+5.1*seed)/(1+0.29*z);
            float head = seed*78.0 + speed*s.t;
            float age = fract((head-floor(grid.y))/period)*period;
            if (age >= s.k.x+1.0) continue;
            float highlight = 1.0-smoothstep(0.55,1.65,age);
            float alpha = exp(-age*3.4/s.k.x) * (1-smoothstep(s.k.x-2.0,s.k.x+1.0,age));
            float identity = hash(floor(grid) + floor(1.6*s.t+7*seed));
            float aa = clamp(1.75*s.px*rows + 0.027*z,0.024,0.55);
            float mark = glyph(fract(grid)-0.5,identity,aa);
            float3 green = mix(float3(0.026,0.68,0.245),float3(0.71,1,0.86),highlight);
            float light = mark*(0.66+0.33*identity) + 0.115*exp(-9*sq(fract(grid.x)-0.5));
            c += green * light * alpha * pow(s.k.y,z);
        }
        return c;
    }

    float3 splitFlap(Scene s) {
        float2 grid = s.p * float2(13.5,9.0);
        float2 cell = floor(grid);
        float2 q = fract(grid)-0.5;
        float phase = s.t*s.k.x + 0.027*cell.x+0.08*cell.y+hash(cell)*0.82;
        float flip = saturate(fract(phase)/(0.52*s.k.x));
        float face = cos(flip*3.141593);
        bool top = q.y > 0;
        bool folding = top == (face>0) && abs(q.y)<abs(face)*0.5;
        float stamp = floor(phase) - (folding ? step(0.0,face) : float(!top));
        float2 p = q;
        if (folding) p.y /= max(0.001,abs(face));
        float seed = hash(cell+stamp*11.1);
        float plate = fill(box(q, float2(0.5)-s.k.y),0.012);
        float3 ink = mix(float3(0.55,0.30,0.08),float3(0.95,0.68,0.29),seed);
        float3 panel = float3(0.042,0.059,0.079) * (1.1 + 0.36*p.y);
        panel += ink * glyph(p*1.10,seed,0.055+16*s.px) * step(0.15,seed) * 0.58;
        if (folding) panel *= 0.21+0.79*abs(face);
        panel *= 1.0 - 0.85*line(q.y,0.013,0.008);
        return mix(float3(0.006,0.011,0.019),panel,plate);
    }

    float3 punchedTape(Scene s) {
        float3 c = float3(0.068,0.034,0.018) + 0.073*noise(s.p*6);
        for (int i=0;i<3;++i) {
            float z = float(i);
            float2 p = rot(s.p, s.k.y*(i==1 ? -1.19 : 1.0) + 0.095*z);
            p.y += 0.324*(z-1.0)+0.038*sin(s.t*0.18+z);
            float w = 0.14;
            float aa = max(s.px,0.0007);
            c *= 1.0-0.6*fill(abs(p.y+0.021)-w,0.017);
            float2 g = p * (4.5/w);
            g.x += (i==1 ? 1 : -1)*s.t*1.4 + z*3;
            float r = length(fract(g+0.5)-0.5);
            float2 cell = floor(g+0.5);
            float hole = cell.y == 1 ? 0.127 : 0.285*step(hash(cell+z*4.2),s.k.x);
            float3 paper = float3(0.27,0.16,0.062)*(0.64+z*0.2+0.11*noise(g*8.0));
            paper += 0.081*exp(-480*abs(abs(p.y)-w));
            float3 lit = float3(0.87,0.51,0.095) * (0.36+0.61*sq(cos(p.x*3+z)));
            if (hole>0) paper = mix(paper,lit+0.2*c,fill(r-hole,aa*19.0));
            c = mix(c,paper,fill(abs(p.y)-w,aa));
        }
        return c;
    }

    float3 circuit(Scene s) {
        float2 g = s.p*12.0;
        float2 p = fract(g)-0.5;
        float seed = hash(floor(g));
        if (seed<0.5) p.x *= -1.0;
        float2 a = p - (p.x+p.y>0 ? 0.5 : -0.5);
        float wire = abs(length(a)-0.5);
        float u = atan2(abs(a.y),abs(a.x))*0.63662;
        if (fract(dot(floor(g),float2(0.5))) < 0.5) u = 1.0-u;
        float path = min(abs(u-0.5),min(u,1.0-u));
        float phase = u+0.14*sin(3.141593*u)*(2.0*seed-1.0) + dot(g,float2(0.087,-0.062));
        float d = abs(fract(phase - s.t*0.28 + 0.5)-0.5);
        float wave = exp(-sq(d/(0.34*s.k.x)));
        float aa = min(s.px*10,0.05);
        float copper = line(wire,s.k.y*0.58,aa);
        float via = length(float2(path*0.8,wire));
        float3 c = float3(0.013,0.048,0.056)+0.021*noise(g*2.7);
        c += float3(0.033,0.20,0.17) * copper + float3(0.12,0.16,0.07)*line(via-0.083,0.023,aa);
        c += float3(0.10,0.61,0.45) * wave*(0.55*copper+0.34*exp(-14*wire));
        c += float3(0.72,0.67,0.23) * fill(via-0.053,aa) * wave;
        return c;
    }

    float3 mainframe(Scene s) {
        float2 panel = s.p*float2(3.8,5.1);
        float rack = hash(floor(panel));
        float2 q = fract(panel)-0.5;
        float3 c = float3(0.071,0.065,0.073)*(0.89+0.3*q.y+0.18*rack);
        float2 g = panel*float2(9,6);
        float2 cell = floor(g);
        float2 p = fract(g)-0.5;
        float r = length(p);
        float tick = s.t/2.6+hash(cell);
        float state = step(hash(cell+floor(tick)),s.k.x);
        float power = mix(step(hash(cell+floor(tick)-1),s.k.x),state,
                          smoothstep(0.0,s.k.y,fract(tick)*2.6));
        float3 tint = mix(float3(1,0.11,0.018),float3(1,0.65,0.094),step(0.57,rack));
        if (abs(q.x)<0.412 && q.y<0.327 && q.y> -0.33) {
            c *= 1.0-0.83*fill(r-0.235,0.048);
            c += tint*(0.069+power*0.83)*fill(r-0.161,0.05);
            c += tint*power*0.32*exp(-sq(r*3.1));
        } else if (q.y>0.36 && abs(q.x + 0.13)<0.23) {
            c += 0.14*line(q.y-0.398,0.012,0.017)*step(0.28,hash(float2(floor(g.x*12),0.1)));
        }
        return mix(float3(0.012),c,fill(box(q,float2(0.48,0.469)),0.009));
    }

    float3 scene(Scene s) {
        if (s.mode==0) return glyphRain(s);
        if (s.mode==1) return splitFlap(s);
        if (s.mode==2) return punchedTape(s);
        if (s.mode==3) return circuit(s);
        return mainframe(s);
    }
    """
}
