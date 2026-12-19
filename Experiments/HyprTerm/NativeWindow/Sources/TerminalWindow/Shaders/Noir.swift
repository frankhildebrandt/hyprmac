extension ShaderSource {
  static let noir = """
    float3 blinds(Scene s) {
        float2 p = s.p;
        float t = s.t*0.095;
        float2 window = float2(p.x+0.12*p.y,p.y+s.k.x*p.x);
        float base = noise(p*1.7+float2(0,-t));
        float smoke = fbm(p*float2(4.0,2.1)+float2(0.39*sin(6.7*p.y+t),-t)+1.2*base);
        float penumbra = 0.045+0.15*s.uv.x;
        float width = 0.244+0.026*sin(t*1.8);
        float slats = line(fract(window.y*8.6)-0.5,width,penumbra);
        float frame = fill(box(window,float2(0.654,0.451)),0.049);
        frame *= 1.0-0.91*line(window.x+0.16,0.041,0.024);
        float3 c = float3(0.021,0.027,0.044) + 0.015*noise(p*191);
        float shaft = frame*slats*(0.39+0.65*(1-s.uv.x));
        c += float3(0.33,0.36,0.39)*shaft*0.73;
        float vapor = smoke*smoke*s.k.y*(shaft*1.46+0.31);
        return c + float3(0.55,0.64,0.72)*vapor;
    }

    // The same defocused street is sampled through every drop.
    float3 streetLights(float2 p, float t) {
        float3 c = float3(0.012,0.036,0.076);
        c += float3(0.11,0.12,0.17)*exp(-3*abs(p.y-0.08));
        for (int i=0;i<3;++i) {
            float z = float(i);
            float2 g = p*(4.1+z*2.7)+float2(11.9*z+0.064*t,z*36);
            float2 cell = floor(g);
            float seed = hash(cell);
            float2 q = fract(g) - (0.25+0.5*random2(cell));
            float r = length(q);
            float radius = 0.076+0.13*hash(cell+7.7);
            float3 tint = mix(float3(1,0.31,0.064),float3(0.006,0.57,0.91),step(0.51,seed));
            float light = 0.41*fill(r-radius,0.066)+0.29*exp(-r*6.4);
            c += tint*light*exp(-4*abs(p.y))*smoothstep(0.23,0.61,hash(cell-3));
        }
        return c;
    }

    float3 rainOnGlass(Scene s) {
        float2 p = s.p;
        float t = s.t*0.14;
        float2 shift = float2(0);
        float highlight = 0, shadow = 0;
        for (int i=0;i<3;++i) {
            float z = float(i);
            float2 g = p*float2(10.0+12.0*z,4.0+9.0*z) + 23.1*z;
            float column = floor(g.x);
            float seed = hash(float2(column,z+9));
            float fall = seed*8+t*(0.48+0.52*seed);
            if (i<2) g.y += fall - sin(6.283185*fall)*0.141;
            float2 cell = floor(g);
            if (hash(cell+4.0)>s.k.x) continue;
            float2 q = fract(g) - 0.25 - 0.5*random2(cell);
            q.x += 0.024*sin(7.5*q.y+seed*3.0);
            q.y *= 1.65;
            float size = (0.092+0.066*seed)*(1.0+0.15*cos(6.283185*fall));
            float2 lens = q/size;
            float r = length(lens);
            float drop = fill(r-1,0.16);
            float trail = smoothstep(0.05,0.17,q.y)*(1-smoothstep(0.23,0.39,q.y));
            if (i<2) shadow += 0.14*trail*exp(-sq(q.x/0.044));
            shift += lens*drop;
            highlight += 0.64*exp(-sq(length(lens-float2(-0.31,-0.46))*4.2));
            highlight += 0.18*line(r-0.83,0.052,0.12)*saturate(lens.y);
            shadow += 0.65*drop*saturate(lens.y+0.37);
        }
        float3 c = streetLights(p-shift*s.k.y,t);
        return c*(1.0-saturate(shadow)) + float3(0.5,0.75,1)*highlight;
    }

    float3 wetNeon(Scene s) {
        float2 p = s.p;
        float t = s.t*0.21;
        float3 c = float3(0.018,0.009,0.037);
        float2 pavement = p*float2(17,89);
        float grain = hash(floor(p*505.0));
        float rough = 0.75*noise(pavement)*0.87+0.34*noise(pavement*3.3);
        float water = smoothstep(0.83-0.66*s.k.x,1.02-0.43*s.k.x,rough+0.24*grain);
        float warp = (rough-0.48)*0.42+0.054*noise(p*6);
        for (int i=0;i<5;++i) {
            float k = float(i);
            float x = 0.32*(k-2)+0.11*sin(k*7.9);
            float d = p.x-x+warp-0.14*p.y;
            float3 neon = spectrum(0.875+0.336*k+s.k.y);
            float active = 0.68+0.29*sin(2*t+k*2.7+0.68*cos(t*1.3));
            float width = 0.041+0.067*s.uv.y;
            float band = exp(-sq(d/width)) + 0.41*exp(-5.3*abs(d));
            c += neon*active*band*(0.06+0.65*water)*exp(-1.22*s.uv.y);
        }
        return c+0.029*grain;
    }

    float3 nightWindows(Scene s) {
        float3 fog = float3(0.11,0.17,0.28);
        float3 c = mix(float3(0.019,0.031,0.087),fog,0.32+s.k.y*s.uv.y);
        for (int i=0;i<3;++i) {
            float z = float(i);
            float2 g = s.p*(7.6-2.2*z) + float2(s.t*(0.013+0.017*z),22*z);
            float block = floor(g.x);
            float seed = hash(float2(block,z));
            float height = -0.02+0.53*seed-0.241*z;
            float side = abs(fract(g.x)-0.5);
            if (side > 0.37+0.12*seed || s.p.y>height) continue;
            float2 windows = g*float2(10,9);
            float2 cell = floor(windows);
            float2 p = fract(windows)-0.5;
            float on = s.t*0.106+hash(cell+91);
            float lit = mix(step(hash(cell+floor(on)),s.k.x),step(hash(cell+1+floor(on)),s.k.x),
                            smoothstep(0.7,1.0,fract(on)));
            float3 shade = float3(0.009,0.012,0.03)+float3(0.014,0.031,0.071)*seed;
            float3 amber = mix(float3(1.0,0.52,0.13),float3(0.44,0.70,0.94),step(0.79,hash(cell)));
            float light = fill(box(p,float2(0.27,0.31)),0.086)*lit;
            shade += amber*light*(0.28+0.31*hash(cell+7));
            c = mix(shade,fog,s.k.y*(1.02-0.42*z));
        }
        return c;
    }

    float3 longExposure(Scene s) {
        float2 p = s.p;
        float t = s.t*0.39;
        float y = 0.16-p.y;
        float z = clamp(y,0.0,1.6);
        float bend = s.k.y*(1.26*sin(5.5*z+0.72)-0.87);
        float3 c = float3(0.015,0.017,0.051)+float3(0.115,0.062,0.094)*exp(-8*abs(y));
        float road = p.x-bend;
        c *= 1.0 - 0.59*fill(abs(road)-0.88*z,0.033)*step(0.0,y);
        for (int i=0;i<12;++i) {
            float k = float(i);
            float signX = i<6 ? -1.0 : 1.0;
            float lane = (0.25+0.17*fmod(k,6.0))*signX;
            float3 color = i<6 ? float3(1,0.079,0.037) : float3(1,0.74,0.36);
            float d = road - lane*s.k.x*(1.0+1.12*z)*z;
            float flicker = 0.21+0.72*noise(float2(log(z+0.063)*3.2-signX*t,5.7*k));
            float strip = line(d,0.003+0.016*z,s.px*1.6);
            float glow = exp(-abs(d)/(0.011+0.051*z));
            c += color*flicker*(0.64*strip+0.173*glow)*smoothstep(0,0.11,y);
        }
        return c;
    }

    float3 scene(Scene s) {
        if (s.mode==0) return blinds(s);
        if (s.mode==1) return rainOnGlass(s);
        if (s.mode==2) return wetNeon(s);
        if (s.mode==3) return nightWindows(s);
        return longExposure(s);
    }
    """
}
