extension ShaderSource {
  static let artwork = """
    float plate(float2 p, float angle, float t, float aa) {
        float2 g = rot(p,angle)*49.0;
        float2 center = rot((floor(g)+0.5)/49.0,-angle);
        float wave = 0.5+0.5*sin(9*center.y-4*center.x+t+2.6*sin(3.9*center.x+0.65*t));
        float size = 0.057+0.38*smoothstep(-0.2,0.98,wave);
        return fill(length(fract(g)-0.5)-size,min(0.13,30.0*aa));
    }

    float3 halftone(Scene s) {
        float t = s.t*0.25;
        float2 p = s.p;
        float a = plate(p,0.18,t,s.px);
        float b = plate(p+float2(0.24,-0.32)*s.k.y,-0.28,t+0.23,s.px);
        float3 c = float3(0.014,0.032,0.075)+0.019*noise(440*p);
        float3 dots = float3(0.041,0.47,0.69)*a+float3(0.73,0.093,0.11)*b;
        return c + dots*(1.0-0.42*a*b)*s.k.x;
    }

    float3 canyon(Scene s) {
        float t = s.t*0.072;
        float layers = floor(s.k.x+0.5);
        float2 p = s.p;
        p.x -= 0.076*sin(6.7*p.y+t)-0.058;
        float3 c = float3(0.88,0.416,0.21)*(0.58+0.15*sin(3.9*p.y+t));
        c += 0.26*fill(length(p-float2(0,0.17))-0.052,s.px);
        for (int i=0;i<10;++i) {
            if (float(i)>=layers) break;
            float z = float(i)/layers;
            float2 offset = float2(0.041*cos(2*t+3.1*z),0.14*z);
            float2 q = p+offset;
            float noiseY = noise(q*float2(4,8)+i*8.6);
            float gap = abs(q.x) - (0.123+0.73*z+0.19*q.y-0.062*sin(9.1*q.y+9*z));
            float shelf = -(q.y+0.017+z*0.71+0.063*sin(q.x*20+5*z));
            float edge = max(gap,shelf) + 0.103*(noiseY-0.5);
            float3 tint = mix(float3(0.46,0.118,0.053),float3(0.22,0.051,0.178),smoothstep(0,0.44,z));
            tint = mix(tint,float3(0.017,0.046,0.118),smoothstep(0.33,0.86,z));
            float shade = exp(-40*abs(edge+0.023));
            c *= 1.0-s.k.y*shade;
            c = mix(c,tint*(1.31-0.58*z),smoothstep(-s.px,s.px,edge));
            c += float3(0.29,0.126,0.092)*exp(-266*abs(edge));
        }
        return c+0.015*noise(540*p);
    }

    float3 decoFans(Scene s) {
        float2 g = s.p*5.2;
        float row = floor(g.y/0.61);
        float dist = 0;
        float angle = 0;
        for (int i=0;i<3;i++) {
            float y = row-float(i);
            float2 q = float2(fract(g.x-y*0.5)-0.5,g.y-0.61*y);
            float r = length(q);
            if (r<0.745) {
                dist = r;
                angle = atan2(q.x,q.y+0.001);
            }
        }
        float t = s.t*0.29;
        float rings = floor(s.k.x+0.5);
        float lineRadius = fract((0.745-dist)*rings*2.7+0.5)-0.5;
        float arc = line(lineRadius,0.063,clamp(s.px*4.3*rings,0.03,0.31));
        float strut = line(fract(angle*7.9+0.5)-0.5,0.048,clamp(s.px*23,0.041,0.28));
        float outer = line(dist-0.731,0.011,s.px*5.2);
        float cut = smoothstep(0.39,0.42,dist);
        float detail = max(strut*(1.0-cut),arc*cut);
        float shine = sin(s.p.x*3.1+s.p.y*2.4+t+0.16*sin(angle*10));
        float3 gold = mix(float3(0.37,0.19,0.039),float3(0.98,0.72,0.29),
                          exp(-sq(shine/s.k.y)));
        float3 enamel = float3(0.018,0.047,0.064)*(0.68+0.36*dist);
        return enamel+gold*max(0.61*detail,0.82*outer);
    }

    float3 goldSeams(Scene s) {
        float2 p = s.p;
        float2 q = p*3.9;
        q += 0.11*float2(fbm(3*q),fbm(q*4.1+11));
        q += 0.032*float2(noise(13*q),noise(11*q));
        float3 tile = cells(q);
        float t = s.t*0.204;
        float shade = noise(p*1.78+1.23);
        float glaze = 0.66+0.29*noise(p*6.8)+0.23*noise(p*96.0);
        float3 c = float3(0.009,0.038,0.071) + float3(0.069,0.28,0.38)*tile.z*s.k.y;
        c *= glaze*(0.78+0.23*tile.x);
        float seam = fill(tile.y-s.k.x,3.8*s.px);
        float shine = exp(-sq(sin(4*p.x+2.7*p.y+t)*3.2));
        float3 gold = mix(float3(0.44,0.213,0.061),float3(1,0.78,0.31),shine);
        float repaired = smoothstep(0.22,0.49,shade);
        return c + gold*repaired*(0.83*seam+0.15*exp(-18*tile.y));
    }

    float3 stainedGlass(Scene s) {
        float2 p = s.p;
        float2 q = rot(p,0.24);
        float r = length(q);
        float angle = atan2(q.y,q.x+0.00001);
        float sector = abs(fract(6.0*angle/3.141593+0.5)-0.5);
        float3 tile = cells(p*6.9);
        float seam = tile.y;
        float color = tile.z;
        if (r<0.382) {
            float petal = length(float2((r-0.243)*1.21,sector*0.37));
            seam = min(abs(petal-0.106),abs(petal-0.157))*6.1;
            seam = min(seam,(0.5-sector)*r*3.2);
            color = petal<0.106 ? 0.181 : (petal<0.157 ? 0.782 : 0.557);
        }
        if (r<0.097) {
            color = 0.936;
            seam = abs(r-0.088)*6.7;
        }
        seam = min(seam,abs(r-0.382)*6.5);
        float t = s.t*0.207;
        float2 shaft = p-float2(0.47*cos(t),0.21*sin(t*1.41));
        float light = 0.21+0.58*exp(-4.3*dot(shaft,shaft));
        float3 jewel = pow(spectrum(0.78*color+0.511),float3(2.6));
        jewel = mix(float3(0.291),jewel,s.k.y);
        float ridges = 0.54+0.62*fbm(25*p);
        float3 glass = jewel*light*ridges;
        return mix(float3(0.012,0.013,0.018),glass,smoothstep(s.k.x-4*s.px,s.k.x+4*s.px,seam));
    }

    float3 scene(Scene s) {
        if (s.mode==0) return halftone(s);
        if (s.mode==1) return canyon(s);
        if (s.mode==2) return decoFans(s);
        if (s.mode==3) return goldSeams(s);
        return stainedGlass(s);
    }
    """
}
