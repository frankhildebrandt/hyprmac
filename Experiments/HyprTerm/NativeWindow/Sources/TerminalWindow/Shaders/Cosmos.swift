extension ShaderSource {
  static let cosmos = """
    float3 distantSky(float2 p, float t) {
        float2 g = (p+float2(0.005*t,0))*93;
        float2 spot = fract(g) - 0.2 - 0.6*random2(floor(g));
        float stars = exp(-133*dot(spot,spot))*smoothstep(0.932,1.0,hash(floor(g)+4));
        float dust = fbm(p*float2(2.7,4.1)+float2(0,t*0.05));
        return float3(0.009,0.011,0.029) + sq(dust)*float3(0.06,0.042,0.092) + 0.57*stars;
    }

    // Two drifting streams of material meet at the bright, curved inner edge.
    float3 eventHorizon(Scene s) {
        float t = s.t*0.31;
        float2 p = rot(s.p,0.19);
        float r = max(0.0001,length(p));
        float2 unit = p/r;
        float3 c = distantSky(p*(1.0-0.017/(r*r+0.001)),t);
        c *= smoothstep(0.179,0.192,r);
        float bias = 1.0-s.k.y*unit.x*0.85;
        float halo = exp(-35*abs(r-0.184));
        float ring = exp(-343*abs(r-0.184));
        float bend = 0.035*exp(-sq(p.x*3.1));
        float2 disk = float2(p.x,(p.y+bend*1.17)/s.k.x);
        float nearSide = 1-smoothstep(-0.02,0.012,p.y+bend);
        float radius = length(disk);
        float spread = max(0.0,radius-0.186);
        float2 stream = disk/max(length(disk),0.0001);
        float wind = 0.73*noise(rot(stream,1.5*t)*5.3+radius*36);
        wind += 0.27*noise(rot(stream,t*0.44)*12.0+radius*91);
        float stripe = 0.41+0.59*noise(float2(radius*131,wind*2));
        float plane = exp(-4.9*spread) * stripe * smoothstep(0.144,0.189,radius);
        plane *= mix(smoothstep(0.187,0.193,r),1.0,nearSide);
        float arcR = length(p*float2(1,0.91));
        float arc = exp(-36*abs(arcR-0.217)) * smoothstep(-0.043,0.089,p.y);
        arc *= 0.21+0.69*noise(rot(unit,t)*6.7+arcR*128);
        float light = (0.32*halo+0.64*ring+arc+plane*(0.6+wind))*bias;
        c += float3(0.88,0.32,0.063)*light+float3(0.48,0.61,0.44)*light*light;
        return c;
    }

    float3 gasGiant(Scene s) {
        float t = s.t*0.083;
        float2 p = rot(s.p-float2(0.27,-0.13),0.34);
        float r = length(p);
        float3 c = distantSky(s.p,t);
        float radius = 0.366;
        float2 uv = p/radius;
        float3 n = float3(uv,sqrt(saturate(1.0-dot(uv,uv))));
        float3 sun = normalize(float3(-0.71,0.51,0.64));
        float y = n.y*sqrt(1.0-sq(s.k.x))+n.z*s.k.x;
        float2 cloud = float2(n.x-t,4.3*y);
        float b = y+0.154*(fbm(cloud*3.1+t*0.33)-0.5)*s.k.y;
        float stria = noise(float2(45*b,1.2));
        float3 body = mix(float3(0.34,0.093,0.058),float3(0.91,0.71,0.51),
                          0.29*stria+0.71*noise(float2(b*17,2)));
        body *= 0.68+0.27*stria+0.14*noise(float2(b*111,1));
        body *= 0.061+0.87*pow(saturate(dot(n,sun)),0.85);
        float off = length(float2(p.x,p.y/s.k.x));
        body *= 1.0-0.33*fill(abs(y-0.14)-0.046,0.011);
        c = mix(c,body,fill(r-radius,s.px));
        float bands = 0.34+0.49*noise(float2(off*158,12))+0.17*cos(off*611);
        float rings = fill(abs(off-0.619)-0.165,0.008)*(1-0.91*fill(abs(off-0.651)-0.012,0.001));
        float night = smoothstep(-0.17,0.19,-p.x+0.61-p.y/s.k.x);
        float front = p.y < 0 ? 1.0 : smoothstep(radius-s.px,radius+s.px,r);
        float3 tint = mix(float3(0.86,0.51,0.23),float3(0.48,0.36,0.31),smoothstep(0.48,0.77,off));
        return mix(c,tint*(0.12+0.77*night),rings*bands*front);
    }

    float3 eclipse(Scene s) {
        float r = max(length(s.p),0.00001);
        float2 v = s.p/r;
        float t = s.t*0.104;
        float d = r-0.208;
        float3 c = distantSky(s.p,t);
        float filaments = 0;
        for (int i=0;i<3;i++) {
            float z = float(i);
            float2 q = rot(v,0.023*sin(3*r+t*2+z)+0.053*r);
            float seed = noise(q*s.k.y*(1.0+z*8.6)+0.47*t);
            filaments += (0.97-0.21*z)*seed*seed;
        }
        float halo = exp(-max(d,0.0)*5.9/s.k.x);
        float flash = exp(-14*length(v-float2(-0.84,0.543)));
        c += float3(0.58,0.74,0.99)*halo*(0.098+0.27*filaments);
        c += float3(0.81,0.88,0.99)*exp(-192*abs(d))*(0.51+0.36*filaments);
        c += float3(0.96,0.69,0.58)*flash*exp(-23*abs(d));
        float prominence = abs(length(s.p-float2(0.182,-0.087))-0.023-0.003*sin(4*t));
        c += float3(0.89,0.061,0.18)*exp(-342*prominence);
        return mix(float3(0.003,0.004,0.011),c,smoothstep(-0.003,0.001,d));
    }

    float3 brassBall(float2 q, float size, float sheen) {
        float2 p = q/size;
        float z = sqrt(saturate(1-dot(p,p)));
        float highlight = exp(-sq(length(p-float2(-0.27,0.38))*4));
        float light = saturate(dot(float3(p,z),float3(-0.61,0.53,0.51)));
        return float3(0.59,0.36,0.12)*(0.15+0.86*light)+sheen*highlight*float3(1,0.93,0.67);
    }

    float3 orrery(Scene s) {
        float3 c = float3(0.031,0.027,0.037)+0.018*noise(s.p*19);
        for (int side=0;side<2;++side) {
            for (int i=6;i>=0;--i) {
                float k = float(i);
                float a = s.t*(0.31/(1.0+0.49*k))+k*2.39;
                float2 p = rot(s.p,0.19*sin(k*2.6)+0.16);
                float r = 0.116+0.097*k;
                float tilt = s.k.x*(1-0.19*sin(3.1*k));
                float2 position = r*float2(cos(a),tilt*sin(a));
                float d = abs(length(p/float2(1,tilt))-r);
                float3 brass = float3(0.51,0.31,0.13);
                if ((p.y<0)==(side==1)) c += brass*(0.52*line(d,0.0018,s.px/tilt)+0.081*exp(-71*d));
                if ((position.y<0)!=(side==1)) continue;
                c = mix(c,brass*0.57,line(segment(p,float2(0),position),0.0021,s.px));
                float size = 0.017+0.022*hash(float2(k,7.9));
                float2 q = p-position;
                c = mix(c,brassBall(q,size,s.k.y),fill(length(q)-size,s.px));
            }
            if (side==0) c = mix(c,brassBall(s.p,0.062,s.k.y),fill(length(s.p)-0.062,s.px));
        }
        return c;
    }

    float3 orbitalNight(Scene s) {
        float2 p = rot(s.p,-0.24)+float2(0,0.891);
        float r = length(p);
        float t = s.t*0.063;
        float3 c = distantSky(s.p,t);
        float d = r-1.10;
        if (d<0) {
            float3 n = float3(p/1.10,sqrt(saturate(1-sq(r/1.10))));
            float2 map = float2(n.x+0.34*n.z+0.31*t,n.z);
            float land = fbm(4.3*map);
            float3 cell = cells(24*map+noise(map*6.6));
            float city = smoothstep(0.75-0.74*s.k.x,0.92-0.59*s.k.x,land);
            float roads = exp(-26*cell.y)+0.26*exp(-5*cell.y);
            float lights = noise(379*map);
            c = float3(0.006,0.02,0.049)+float3(0.025,0.031,0.056)*land;
            c += float3(1,0.57,0.136)*city*roads*(0.21+1.04*lights)*smoothstep(0.0,0.11,-d);
        }
        float3 rim = float3(0.11,0.53,1.0)*s.k.y;
        return c+rim*(0.69*exp(-11*abs(d))+1.68*exp(-126*abs(d)));
    }

    float3 scene(Scene s) {
        if (s.mode==0) return eventHorizon(s);
        if (s.mode==1) return gasGiant(s);
        if (s.mode==2) return eclipse(s);
        if (s.mode==3) return orrery(s);
        return orbitalNight(s);
    }
    """
}
