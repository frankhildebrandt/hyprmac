extension ShaderSource {
  static let futurism = """
    float3 synthHorizon(Scene s) {
        float2 p = s.p;
        float t = s.t*0.19;
        float h = (s.k.x-0.5)/s.zoom;
        float y = p.y-h;
        float2 sun = float2(p.x-0.09,y-0.73*s.k.y);
        float r = length(sun);
        float3 c = float3(0.026,0.008,0.082) + float3(0.31,0.049,0.253)*exp(-6*abs(y));
        c += float3(0.45,0.091,0.095)*exp(-5*abs(r-s.k.y))*0.49;
        float2 g = p*74.0;
        c += step(0.98,hash(floor(g)))*0.46*exp(-sq(9*length(fract(g)-0.5)));
        float q = sun.y/s.k.y;
        float cut = 0.53*(1.0-smoothstep(-0.61,0.41,q));
        float stripe = smoothstep(cut-0.09,cut,fract(q*5.7+t*0.19));
        float3 warm = mix(float3(0.78,0.025,0.26),float3(1,0.58,0.13),smoothstep(-1.0,1.0,q));
        c = mix(c,warm*0.86,fill(r-s.k.y,s.px)*stripe);
        for (int i=0;i<2;++i) {
            float x = p.x + 7.9*float(i)+t*(0.01+0.01*float(i));
            float ridge = fbm(float2(6*x,1.2));
            float top = (0.062+0.33*smoothstep(0.04,0.93,abs(p.x)))*ridge - 0.04*i;
            float3 rock = mix(float3(0.132,0.029,0.19),float3(0.034,0.008,0.078),float(i));
            c = mix(c,rock*(0.64+0.47*ridge)+0.089*exp(-190*abs(y-top)),fill(y-top,s.px));
        }
        float z = 0.34/max(-y,0.004);
        float2 grid = float2(p.x*7.9*z,3.8*z-t);
        float2 aa = clamp(fwidth(grid),0.002,0.22);
        if (y < 0) {
            float2 d = abs(fract(grid+0.5)-0.5);
            float2 lines = 1-smoothstep(float2(0),aa+0.023,d);
            float lineLight = max(lines.x,lines.y)*smoothstep(0.024,0.21,-y);
            c = float3(0.042,0.012,0.087)+float3(0.40,0.043,0.56)*lineLight;
            c += float3(0.51,0.029,0.15)*exp(22*y-2.7*abs(sun.x));
        }
        return c;
    }

    float3 corridor(Scene s) {
        float2 p = rot(s.p,s.k.y);
        float2 q = abs(p)/float2(1.34,1);
        float radius = max(max(q.x,q.y),0.76*(q.x+q.y));
        float distance = 1.0/max(radius,0.003);
        float depth = (distance+s.t*0.52)/s.k.x;
        float axis = (q.y>q.x ? q.x : q.y)/max(radius,0.001);
        float panel = abs(fract(depth)-0.5);
        float fog = exp(-0.21*distance);
        float aa = clamp(fwidth(depth)*0.51,0.005,0.22);
        float3 c = float3(0.067,0.106,0.138);
        c *= 0.27+0.73*smoothstep(0.06,0.45,panel);
        c *= 0.8 + 0.28*hash(float2(floor(depth),floor(axis*6)));
        c += 0.095*line(axis-0.19,0.005,0.009);
        float interval = 0.82*step(0.2,hash(float2(floor(depth),11)))+0.18;
        float trim = line(panel-0.084,0.018,aa);
        float panelLight = exp(-abs(panel-0.084)*13.2);
        float3 color = q.x > q.y ? float3(1,0.36,0.064) : float3(0.45,0.76,1);
        float apertures = line(axis-0.42,0.11,0.018)+line(axis-0.069,0.065,0.008);
        c += color*interval*(0.62*trim+0.42*panelLight)*(0.068+apertures);
        c += float3(0.09,0.27,0.52)*(0.32*exp(-8*panel)+line(axis-0.69,0.009,0.011));
        return float3(0.009,0.014,0.029)+fog*c;
    }

    float slab(float2 q, float height) {
        float width = height*0.155;
        return max(abs(q.x)-width, max(-q.y,q.y-height+0.32*q.x));
    }

    float3 monolith(Scene s) {
        float2 p = s.p;
        float t = s.t*0.094;
        float y = p.y+0.225;
        float height = s.k.x;
        float2 q = float2(p.x-0.13,y);
        float2 origin = float2(0.27*sin(t-0.94),0.14+0.016*cos(t));
        float2 ray = q-origin;
        float mist = fbm(p*float2(3.2,9.1)-float2(0.47*t,0));
        float3 sky = mix(float3(0.022,0.032,0.075),float3(0.36,0.39,0.48),exp(-3.9*abs(y)));
        sky += float3(0.72,0.49,0.22)*exp(-7.4*length(ray));
        sky += float3(0.69,0.67,0.53)*fill(length(ray)-0.067,0.006);
        float blocked = 0.0;
        for (int i=0;i<8;i++) {
            float2 samplePoint = mix(q,origin,(i+0.27)/8.0);
            blocked += fill(slab(samplePoint,height),0.023)*0.125;
        }
        float3 c = sky*(0.72+0.35*mist)+s.k.y*float3(0.56,0.72,0.98)*exp(-4.3*blocked-2.8*length(ray));
        float mountain = 0.096*fbm(float2(p.x*7.3,1.97))-0.015;
        c = mix(c,float3(0.104,0.105,0.157)+0.13*mist,fill(y-mountain,0.004));
        float2 base = float2(q.x-y*2.9*origin.x,y);
        if (y<0) {
            c = mix(float3(0.068,0.066,0.12),float3(0.19,0.213,0.263),mist);
            c *= 1.0-0.81*line(base.x,height*0.155-0.061*y,0.007-0.11*y);
            c *= exp(3.7*y);
        }
        float edge = slab(q,height);
        float3 stone = float3(0.009,0.012,0.028)+float3(0.052,0.072,0.091)*step(q.x,-0.092*height);
        c = mix(c,stone,fill(edge,s.px));
        c += float3(0.46,0.57,0.69)*exp(-181*abs(edge))*saturate(-q.x*18)*0.48;
        return c+0.12*mist*exp(-16*abs(y));
    }

    float2 projectPoint(float3 p, float spin) {
        p.xz = rot(p.xz,spin);
        p.yz = rot(p.yz,0.44+0.32*cos(spin));
        p.xy = rot(p.xy,0.26);
        return p.xy*(0.69/(3.0-p.z));
    }

    float hull(float2 q, float t, int sides) {
        float radius = sides==5 ? 0.894427 : 0.816497;
        float height = sides==5 ? 0.447214 : 0.577350;
        float2 pole = projectPoint(float3(0,1,0),t);
        float2 foot = projectPoint(float3(0,-1,0),t);
        float d = 1.0;
        float angle = 3.141593/float(sides);
        for (int i=0; i<sides; i++) {
            float a = float(i*2)*angle;
            float2 u = projectPoint(float3(radius*cos(a),height,radius*sin(a)),t);
            float2 v = projectPoint(float3(radius*cos(a+angle),-height,radius*sin(a+angle)),t);
            float2 w = projectPoint(float3(radius*cos(a+2*angle),height,radius*sin(a+2*angle)),t);
            float2 l = projectPoint(float3(radius*cos(a+3*angle),-height,radius*sin(a+3*angle)),t);
            d = min(d,min(segment(q,u,w),segment(q,v,l)));
            d = min(d,min(segment(q,u,v),segment(q,v,w)));
            if (sides==5) d = min(d,min(segment(q,u,pole),segment(q,v,foot)));
        }
        return d;
    }

    float3 hologram(Scene s) {
        float t = s.t*0.26;
        float2 p = s.p-float2(0,0.034+0.013*sin(t));
        float3 c = float3(0.011,0.036,0.063);
        float2 base = (s.p+float2(0,0.299))*float2(1,4.7);
        float3 light = float3(0.049,0.73,0.88);
        c += light * (0.61*exp(-21*length(base))+0.23*exp(-175*abs(length(base)-0.123)));
        c += light * 0.11*fill(abs(p.x)-0.75*(p.y+0.34),0.055)*exp(-6*abs(p.y+0.34));
        if (length(p)<0.31) {
            float blend = smoothstep(-0.20,0.20,cos(t*0.78));
            float d1 = blend==0 ? 1.0 : hull(p,t,5);
            float d2 = blend==1 ? 1.0 : hull(p,t,3);
            float beam = mix(line(d2,s.k.x*0.5,s.px),line(d1,s.k.x*0.5,s.px),blend);
            float glow = mix(exp(-62*d2),exp(-62*d1),blend);
            float scan = exp(-sq((p.y-fract(0.49*t)*0.68+0.34)*35));
            c += light*(0.49*beam+0.21*glow)*(0.81+s.k.y*scan*2.8);
            c += float3(0.73,1,0.93)*beam*scan*s.k.y;
        }
        return c;
    }

    float3 shaft(Scene s) {
        float r = max(length(s.p),0.0001);
        float angle = atan2(s.p.y,s.p.x+0.00001);
        float depth = -log2(r)*floor(s.k.x+0.5)*0.24;
        float ring = floor(depth);
        float f = fract(depth);
        float spin = s.t*(fract(0.5*ring)>0 ? 0.084 : -0.092);
        float count = 14+2*floor(8*hash(float2(ring,3)));
        float a = (angle+spin)*0.159155*count;
        float seed = hash(float2(floor(fract(a/count)*count),ring));
        float bevel = exp(-17*f)+0.39*exp(-21*abs(f-0.75));
        float panel = line(fract(a)-0.5,0.44,0.023);
        float3 c = float3(0.064,0.101,0.129)*(0.33+1.6*bevel)*(0.45+seed)*panel;
        float3 lamp = mix(float3(0.11,0.88,0.93),float3(1,0.36,0.063),step(0.8,seed));
        c += lamp*line(f-0.68,0.048,0.024)*panel*step(0.34,seed)*0.62;
        c += lamp*exp(-18*abs(f-0.68))*0.16;
        float3 core = float3(0.075,0.88,0.91)*s.k.y*exp(-r*5.2);
        return c*smoothstep(0.045,0.219,r)+core*(1+1.66*exp(-sq(r*17)));
    }

    float3 scene(Scene s) {
        if (s.mode==0) return synthHorizon(s);
        if (s.mode==1) return corridor(s);
        if (s.mode==2) return monolith(s);
        if (s.mode==3) return hologram(s);
        return shaft(s);
    }
    """
}
