extension ShaderSource {
  static let nature = """
    float3 lamplight(Scene s) {
        float2 p = s.p-float2(-0.26,0.27);
        float t = s.t*0.17;
        float3 c = float3(0.013,0.032,0.074)*(0.65+0.69*fbm(p*3));
        float cone = fill(abs(p.x)-0.055+0.53*p.y,0.032+0.11*abs(p.y))*fill(p.y,0.043);
        float beam = cone*exp(2.36*min(p.y,0.0));
        float light = exp(-8*length(p));
        float3 amber = float3(1,0.62,0.21);
        c += amber*(0.14*beam+0.31*light);
        float post = line(p.x+0.208,0.012,s.px)*step(p.y,0.016);
        float arm = line(segment(p,float2(-0.21,0.014),float2(-0.064,0.062)),0.008,s.px);
        float shade = fill(max(abs(p.x+0.015)-0.098+0.97*p.y,abs(p.y-0.045)-0.031),s.px);
        c = mix(c,float3(0.009,0.018,0.029),max(max(post,arm),shade));
        c += float3(1.0,0.86,0.53)*fill(length(p*float2(0.46,1))-0.021,s.px*1.6);
        float wind = s.k.y*(t+0.31*sin(1.37*t));
        for (int i=0;i<5;++i) {
            float z = float(i);
            float2 g = p*(39-7.5*z) + float2(-wind*2,t*2.7)*(0.64+0.24*z)+6.71*z;
            g.x += 0.26*sin(p.y*6+t+z*2);
            float2 cell = floor(g);
            float seed = hash(cell+4.0);
            float2 q = fract(g) - (0.17+0.66*random2(cell));
            q.x += 0.09*sin(t*2.1+41*seed);
            float flake = exp(-sq(length(q)/(0.032+0.061*seed)));
            float focus = 0.44+0.34*seed;
            c += flake*focus*step(seed,s.k.x*0.72)*(float3(0.098,0.16,0.24)+amber*(light+1.5*beam));
        }
        return c;
    }

    float pine(float2 p, float seed, float aa) {
        float h = 0.47+0.51*seed;
        float y = p.y/h;
        float needles = sin(y*86+seed*19);
        float tier = fract(y*6.5+0.5);
        float branches = (1-y)*(0.194+0.096*tier+0.033*needles)+0.018;
        float trunk = line(p.x,0.016,aa)*step(y,0.43);
        return max(trunk,fill(abs(p.x)-branches,aa))*fill(y-1.0,aa);
    }

    float3 pineForest(Scene s) {
        float t = s.t*0.054;
        float3 c = float3(0.087,0.153,0.263)+float3(0.12,0.166,0.176)*s.uv.y;
        float moon = length(s.p-float2(0.39,0.247));
        c += float3(0.35,0.39,0.37)*(0.75*fill(moon-0.052,s.px)+0.49*exp(-7*moon));
        for (int i=0;i<6;++i) {
            float z = float(i);
            float x = s.p.x+t*(0.06+0.026*z*z)+z*12.7;
            float mist = noise(float2(3.2*x,t));
            float hill = 0.034 - 0.127*z + 0.117*cos(x*4.9)+0.054*mist;
            float y = s.p.y-hill;
            float height = 0.12+0.017*z*z;
            float count = (30.0-4.1*z)*(s.k.x+0.27);
            float g = x*count;
            float seed = hash(float2(floor(g),48.1));
            float2 p = float2(fract(g)-0.41-0.18*hash(float2(floor(g),9.2)),y/height);
            float tree = pine(p,seed,0.61*s.px*count);
            float3 woods = float3(0.031,0.086,0.13)*(1.12-0.169*z);
            c = mix(c,woods,max(tree,fill(y,s.px)));
            float haze = exp(-abs(y+0.019)/(0.008+s.k.y*0.24));
            c += float3(0.047,0.082,0.091)*haze*(0.68+0.42*mist)*(1.0-z*0.15);
        }
        return c;
    }

    float3 basalt(Scene s) {
        float2 p = s.p*5.2;
        float t = s.t*0.13;
        float2 q = p+0.61*float2(noise(p+0.17*t),noise(p*1.16-0.26*t));
        q += 0.23*float2(sin(t+2.3*p.y),cos(t*0.87+p.x));
        float3 stone = cells(q);
        float3 flecks = cells(q*3.1);
        float heat = fbm(p*0.84+float2(0.6*t,0.1*t));
        float d = min(stone.y, flecks.y*1.43 + 0.19 - heat*0.21);
        float seam = s.k.x*(0.34+0.9*heat);
        float light = exp(-d/seam)*s.k.y*(0.46+2.36*heat);
        float grain = noise(27*p)*noise(64*p);
        float3 c = float3(0.036,0.026,0.033)*(0.71+1.28*grain+0.55*stone.z);
        c += float3(1,0.041,0.009)*light + float3(0.76,0.44,0.041)*light*light;
        return c + float3(0.12,0.029,0.011)*exp(-9*stone.y)*grain;
    }

    float3 jellyfish(float2 p, float phase, float2 k, float aa) {
        if (p.y>1.3 || p.y< -4.5 || abs(p.x)>1.65) return float3(0);
        float pulse = sin(phase);
        float span = 0.89+k.x*pulse*0.45;
        float2 q = p/float2(span,0.73-0.23*k.x*pulse);
        q.y -= 0.065*cos(15*q.x+phase);
        float d = length(q);
        float rim = line(d-1.0,0.026,aa);
        float rib = sq(cos(9.0*atan2(q.x,q.y+0.27)+phase*0.27));
        float hood = (0.19+0.15*rib+0.56*pow(saturate(d),6.0))*fill(d-1.0,aa);
        float energy = (hood+0.35*rim)*smoothstep(-0.14,0.02,q.y);
        float y = -p.y;
        energy += 0.33*exp(-4.3*length(q));
        for (int i=0;i<7;++i) {
            float f = float(i)-3.0;
            float len = (4.8-0.79*abs(f))*k.y;
            float x = f*span*0.22+0.091*sin(4*y-phase+f*1.33)+0.23*y*sin(2*y-phase*0.7);
            float tentacle = line(p.x-x,0.025,aa)*fill(y-len,0.34);
            energy += tentacle*0.39*smoothstep(-0.04,0.29,y)*exp(-0.68*y);
        }
        float3 tint = mix(float3(0.091,0.81,0.91),float3(0.69,0.29,1),smoothstep(-0.27,0.79,p.y));
        return tint*energy;
    }

    float3 jellies(Scene s) {
        float t = s.t*0.41;
        float3 c = float3(0.009,0.024,0.054) + float3(0.012,0.071,0.123)*exp(-2.87*s.uv.y);
        for (int i=0;i<6;++i) {
            float z = float(i);
            float phase = t*(0.94+0.084*z)+2.29*z;
            float x = -0.65+z*0.26+0.051*sin(phase*0.49);
            float y = fract(0.372*z+t*0.034+0.27)*1.48-0.63-0.024*cos(phase);
            float size = 0.046+0.096*hash(float2(z,1.482));
            float2 p = (s.p-float2(x,y))/size;
            c += jellyfish(p,phase,s.k,s.px/size)*(0.26+4.9*size);
            c += float3(0.018,0.057,0.063)*exp(-0.96*length(p));
        }
        return c;
    }

    float3 starlings(Scene s) {
        float2 p = s.p;
        float t = s.t*0.19;
        float3 c = mix(float3(0.046,0.099,0.19),float3(0.52,0.26,0.16),sq(s.uv.y));
        c += 0.074*fbm(p*float2(1.8,6)-0.13*t);
        float ridge = -0.492+0.18*fbm(float2(p.x*3.8,0.81));
        c = mix(c,float3(0.046,0.045,0.069),fill(p.y-ridge,s.px));
        p.y += s.k.y*(0.27*sin(p.x*5-0.86*t)+0.073*sin(p.x*12+t));
        float density = 0;
        for (int i=0;i<4;i++) {
            float f = float(i);
            float2 center = float2(0.57*sin(0.61*t+1.4*f),0.15*cos(t+1.62*f));
            float2 q = rot(p-center,0.26*sin(f+t))*float2(4.2,8.6);
            density += exp(-dot(q,q));
        }
        float cloud = smoothstep(0.027,0.76,density);
        for (int i=0;i<2;++i) {
            float z = float(i);
            float2 g = p*(111-48*z)-float2(6.7*t,0.85*t)+12*z;
            float2 cell = floor(g);
            float seed = hash(cell);
            float2 q = fract(g)-0.19-0.62*random2(cell+9.3);
            q.y -= abs(q.x)*0.63*sin(7*t+seed*51.0);
            float wing = length(q*float2(0.69,1.41));
            float bird = fill(wing-0.21,0.081)*step(seed,cloud*s.k.x);
            c *= 1.0 - 0.91*bird;
        }
        return c*(1.0-cloud*s.k.x*0.43);
    }

    float3 scene(Scene s) {
        if (s.mode==0) return lamplight(s);
        if (s.mode==1) return pineForest(s);
        if (s.mode==2) return basalt(s);
        if (s.mode==3) return jellies(s);
        return starlings(s);
    }
    """
}
