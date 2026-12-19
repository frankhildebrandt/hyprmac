extension ShaderSource {
  static let mechanics = """
    float2 charge(float2 p) {
        float q = dot(p,p)+0.001;
        return p * rsqrt(q)/q;
    }

    float3 filings(Scene s) {
        float t = s.t*0.16;
        float2 pole = float2(0.5*s.k.y,0.11*cos(1.7*t));
        float2 second = float2(0.39*cos(t),0.38);
        float2 grid = s.p*65;
        float3 c = float3(0.011,0.027,0.05);
        for (int j=-1;j<=1;j++) {
            for (int i=-1;i<=1;i++) {
                float2 cell = floor(grid)+float2(i,j);
                float2 point = cell+0.12+0.76*random2(cell);
                float2 u = point/65;
                float2 field = charge(u-pole) - charge(u+pole);
                field += 0.42*(charge(u-second)-charge(u+second));
                float2 axis = field*rsqrt(dot(field,field)+0.00001);
                float2 bar = axis * s.k.x*0.59;
                float d = segment(grid-point,-bar,bar);
                float power = sq(dot(axis,float2(-0.587,0.809)));
                float3 steel = mix(float3(0.063,0.14,0.21),float3(0.37,0.68,0.78),power);
                c += steel * line(d,0.063,s.px*38)*(0.47+0.49*hash(cell+7));
            }
        }
        return c + float3(0.14,0.076,0.03)*exp(-9*min(length(s.p-pole),length(s.p+pole)));
    }

    float stoneDist(float2 p, float2 center, float2 size, float angle) {
        return (length(rot(p-center,angle)/size)-1.0)*min(size.x,size.y);
    }

    float bedding(float2 p) {
        float a = stoneDist(p,float2(-0.26,0.139),float2(0.116,0.069),0.54);
        float b = stoneDist(p,float2(-0.109,0.17),float2(0.047,0.041),-0.18);
        float c = stoneDist(p,float2(0.369,-0.139),float2(0.141,0.094),-0.47);
        float d = stoneDist(p,float2(0.31,-0.286),float2(0.053,0.036),0.19);
        float e = stoneDist(p,float2(0.19,-0.24),float2(0.058,0.045),1.1);
        return min(min(a,b),min(min(c,d),e));
    }

    float3 zen(Scene s) {
        float2 p = rot(s.p,0.094);
        float d = bedding(p);
        float influence = 1.0-smoothstep(0.016,s.k.y*1.14,d);
        float plane = p.y+sin(7.7*p.x)*0.011;
        float ring = sin(d*6.283185/s.k.x);
        float groove = mix(sin(plane*6.283185/s.k.x),ring,influence);
        float aa = 1.0-smoothstep(0.16,0.43,s.px/s.k.x);
        float shine = sin(s.t*0.137+0.9*p.x);
        float grain = noise(740*p);
        float3 sand = float3(0.148,0.168,0.218)*(0.8+0.41*grain+aa*groove*(0.27+0.15*shine));
        float shadow = bedding(p+float2(0.019,-0.031)*shine);
        sand *= 1.0-0.73*exp(-49*abs(shadow));
        float2 light = float2(cos(0.18*s.t),sin(0.18*s.t));
        float rim = exp(-91*abs(bedding(p+0.011*light)));
        float3 stone = float3(0.023,0.039,0.059)*(0.57+0.59*grain)+0.083*rim;
        return mix(sand,stone,fill(d,s.px));
    }

    // Adjacent pitch circles share one tooth phase, running in opposite directions.
    float3 gear(float3 c, float2 p, float teeth, float phase, float depth, float aa) {
        float radius = 0.01*teeth;
        float r = length(p);
        if (r>radius+0.041) return c;
        float phi = atan2(p.y,p.x+0.000001)-phase/teeth;
        float crown = smoothstep(-0.36,0.38,cos(phi*teeth));
        float outer = r-radius-depth*(crown-0.5)*0.154;
        float spokes = (abs(sin(phi*3.0))-0.204)*r;
        float cutout = min(min(r-radius*0.26,radius*0.74-r),spokes);
        float d = max(max(outer,cutout),radius*0.071-r);
        float shine = 0.35+0.45*sq(sin(phi+phase/teeth-0.82));
        float3 brass = float3(0.56,0.29,0.087)*shine;
        float bevel = exp(-280*abs(d));
        float groove = line(r-radius*0.842,0.002,aa)+line(r-radius*0.195,0.002,aa);
        float3 metalColor = brass*(0.56+0.73*bevel-0.42*groove);
        float specular = exp(-sq((p.x+p.y-0.034)/0.061));
        metalColor += float3(0.32,0.23,0.13)*bevel*specular;
        c *= 1.0-0.83*fill(d-0.011,0.013);
        return mix(c,metalColor,fill(d,aa));
    }

    float3 clockwork(Scene s) {
        float3 c = float3(0.018,0.016,0.021);
        float t = s.t*1.72;
        float2 p = s.p - float2(-0.13,0.04);
        for (int i=0;i<4;i++) {
            float a = float(i)*1.571+0.4;
            float2 offset = float2(cos(a),sin(a));
            c = gear(c,p-offset*0.72,32,t,s.k.x,s.px);
        }
        c *= 0.42;
        c = gear(c,p,27,t,s.k.x,s.px);
        for (int i=0;i<4;i++) {
            float n = i==0 ? 21 : (i==1 ? 14 : (i==2 ? 19 : 23));
            float a = float(i)*1.57079633+0.38;
            float offset = (27+n)*a+(n-1)*3.141593;
            float2 q = p-0.01*(27+n)*float2(cos(a),sin(a));
            c = gear(c,q,n,offset-t,s.k.x,s.px);
        }
        float2 q = rot(p-float2(0.46,-0.21),s.k.y*sin(1.46*t));
        float r = length(q);
        float angle = atan2(q.y,q.x+0.00001);
        float rim = min(abs(r-0.187)-0.011,abs(r-0.133)-0.002);
        float spoke = max(abs(q.y)-0.009,r-0.18);
        float spring = abs(fract(44*r+angle*0.159155)-0.5)*0.0227;
        float d = min(min(spoke,rim),min(r-0.025,max(spring-0.0019,r-0.109)));
        c *= 1-0.67*fill(d-0.015,0.019);
        return mix(c,float3(0.69,0.46,0.213)*(0.46+0.5*sq(sin(angle+0.9))),fill(d,s.px));
    }

    float3 vinyl(Scene s) {
        float t = s.t*0.43;
        float2 p = s.p+float2(0.34,0.23);
        float r = length(p);
        float angle = atan2(p.y,p.x+0.00001);
        float theta = angle + 0.033*sin(t*2.7+41*r);
        float light = exp(-sq(sin(theta-1.11)/s.k.y));
        float groove = cos(903*r+angle-t);
        float fade = 1.0-smoothstep(0.0016,0.0035,s.px);
        float texture = 0.52+0.48*noise(float2(r*258,0.78));
        float3 c = float3(0.021,0.025,0.033)*(0.91+texture*0.47);
        c += float3(0.36,0.47,0.68)*light*(0.52+0.39*texture);
        c *= 1.0+s.k.x*(0.58*groove*fade+0.89*(texture-0.7));
        c *= 1.0-0.65*line(fract(r*6.8)-0.5,0.015,0.011);
        if (r<0.223) {
            float2 q = rot(p,-t);
            c = mix(float3(0.179,0.027,0.061),float3(0.52,0.15,0.076),step(0.019,q.y));
            c += float3(0.46,0.23,0.15)*line(r-0.204,0.004,s.px);
            c += 0.12*line(q.y-0.087,0.009,s.px)*step(abs(q.x),0.118);
            c *= smoothstep(0.013,0.022,r);
        }
        return mix(c,float3(0.061,0.043,0.047),smoothstep(0.942,0.951,r));
    }

    float2 trace(float x, float t, float ratio) {
        float2 point = float2(0.53,0.348)*sin(float2(x+t,x*ratio-0.81*t));
        point += 0.084*float2(sin(2.07*x+0.4*t),cos(x*1.64+t));
        return point*exp(-x*0.024);
    }

    float3 harmonograph(Scene s) {
        float2 p = rot(s.p,0.24*sin(s.t*0.064));
        float3 c = float3(0.014,0.019,0.027);
        if (abs(p.x)>0.68 || abs(p.y)>0.47) return c;
        float t = s.t*0.108;
        float2 previous = trace(0,t,s.k.x);
        float nearest = 1;
        float age = 0;
        for (int i=1;i<=64;++i) {
            float x = 12.56637*float(i)/64;
            float2 next = trace(x,t,s.k.x);
            float d = segment(p,previous,next);
            if (d<nearest) { nearest = d; age = x; }
            previous = next;
        }
        float ink = exp(-0.27*s.k.y*age);
        float lineLight = line(nearest,0.0012,s.px)+0.32*exp(-91*nearest);
        c += float3(0.93,0.76,0.51)*lineLight*ink;
        return c;
    }

    float3 scene(Scene s) {
        if (s.mode==0) return filings(s);
        if (s.mode==1) return zen(s);
        if (s.mode==2) return clockwork(s);
        if (s.mode==3) return vinyl(s);
        return harmonograph(s);
    }
    """
}
