// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Barrulus
// Shared procedural Santa artwork; keep matching copies in the paired shaders.
vec4 over(vec4 b, vec4 f) { return f+b*(1.0-f.a); }
float ink(float d) { return 1.0-smoothstep(-0.65,0.65,d); }
vec4 paint(vec3 c,float d) { float a=ink(d); return vec4(c*a,a); }
float oval(vec2 p,vec2 r) { return (length(p/r)-1.0)*min(r.x,r.y); }
float line(vec2 p,vec2 a,vec2 b,float r) {
    vec2 v=b-a; return length(p-a-v*clamp(dot(p-a,v)/max(dot(v,v),0.001),0.0,1.0))-r;
}
vec4 santa(vec2 p,float blink) {
    vec3 white=vec3(1.0,0.97,0.87), red=vec3(0.8,0.025,0.055);
    vec4 c=paint(vec3(0.24,0.12,0.13),oval(p-vec2(0,2),vec2(12,14)));
    c=over(c,paint(vec3(0.80,0.86,0.88),oval(p-vec2(0,5),vec2(11,12))));
    c=over(c,paint(white,oval(p-vec2(0,6),vec2(9.5,10))));
    c=over(c,paint(vec3(1.0,0.69,0.49),oval(p-vec2(0,-1),vec2(9,8))));
    c=over(c,paint(vec3(0.97,0.32,0.29),oval(vec2(abs(p.x)-6.0,p.y-1.0),vec2(2.7,2))));
    c=over(c,paint(vec3(0.19,0.10,0.09),oval(vec2(abs(p.x)-3.7,p.y+2.0),vec2(1.1,mix(1.45,0.25,blink)))));
    c=over(c,paint(white,line(vec2(abs(p.x),p.y),vec2(2,-5),vec2(5.5,-5.5),0.9)));
    c=over(c,paint(vec3(0.32,0.045,0.04),oval(p-vec2(0,6),vec2(3.4,2.5))));
    c=over(c,paint(white,oval(vec2(abs(p.x)-3.0,p.y-3.8),vec2(4.4,2.4))));
    c=over(c,paint(vec3(1.0,0.52,0.35),oval(p-vec2(0,1.3),vec2(2.5,2.1))));
    // Tapered hat with a floppy tip, broad fur brim and pompom.
    float hat=max(abs(p.x+1.5+0.25*(p.y+9.0))-(10.0+0.52*(p.y+8.0)),max(-23.0-p.y,p.y+8.0));
    c=over(c,paint(red,hat));
    c=over(c,paint(red,line(p,vec2(2,-19),vec2(9,-15),3.2)));
    c=over(c,paint(white,line(p,vec2(-9,-8),vec2(8,-8),2.5)));
    c=over(c,paint(white,length(p-vec2(10,-14))-3.4));
    return c;
}
const float MAX_TRAIL=240.0;
// Lower delay = sleigh stays closer to the pointer (less lag).
const float FOLLOW_DELAY=0.20;
const float SLEIGH_MIN=56.0;
const float TRAIL_LIFE=1.50;
// Fairy dust and gift boxes spawned along the pointer path.
const float FLAKE_LIFE=1.20;
const float FLAKE_FALL=26.0;   // px per second of downward drift
const float FLAKE_DRIFT=7.0;   // px of side-to-side sway
// Time-weighted Hermite interpolation from Witchfire / Vampire Wake.
vec2 curve(vec4 p0,vec4 p1,vec4 p2,vec4 p3,float t) {
    vec2 a=p1.xy*umbriel_size, b=p2.xy*umbriel_size;
    float n=length(b-a), dt=max(p2.z-p1.z,0.001);
    vec2 m0=(b-p0.xy*umbriel_size)*dt/max(p2.z-p0.z,0.001);
    vec2 m1=(p3.xy*umbriel_size-a)*dt/max(p3.z-p1.z,0.001);
    m0*=min(1.0,1.5*n/max(length(m0),0.001));
    m1*=min(1.0,1.5*n/max(length(m1),0.001));
    float t2=t*t,t3=t2*t;
    return (2.0*t3-3.0*t2+1.0)*a+(t3-2.0*t2+t)*m0
        +(-2.0*t3+3.0*t2)*b+(t3-t2)*m1;
}
// Fairy-dust sparkle: soft core plus thin four-point rays. Returns coverage 0..1.
float sparkle(vec2 d,float s) {
    vec2 a=abs(d)/s;
    float core=exp(-dot(a,a)*2.0);
    float rays=max(exp(-a.x*a.x*14.0)*exp(-a.y*1.6), exp(-a.y*a.y*14.0)*exp(-a.x*1.6));
    return clamp(core+rays*0.85,0.0,1.0);
}
// Multi-colour fairy dust particle with a soft glow. Premultiplied.
vec4 dust(vec2 d,float s,float seed,float twinkle) {
    vec3 col=0.55+0.45*cos(6.2832*(seed+vec3(0.0,0.33,0.67)));
    float sp=sparkle(d,s)*twinkle;
    float halo=exp(-dot(d,d)/(s*s*6.0))*0.35*twinkle;
    float a=clamp(sp+halo,0.0,1.0);
    return vec4(col*a,a);
}
// Wrapped gift box with a ribbon cross. Returns premultiplied colour.
vec4 gift(vec2 d,float s,float seed) {
    float ang=(seed-0.5)*0.9;
    vec2 q=vec2(cos(ang)*d.x+sin(ang)*d.y,-sin(ang)*d.x+cos(ang)*d.y);
    vec3 body=vec3(0.80,0.05,0.07);
    vec3 ribbon=vec3(1.0,0.80,0.25);
    float box=ink(max(abs(q.x),abs(q.y))-s);
    float rib=ink(min(abs(q.x),abs(q.y))-s*0.22)*box;
    return over(vec4(body*box,box),vec4(ribbon*rib,rib));
}
// Walk newest to oldest. One pass measures delayed distance; the second draws
// the sleigh and locates all three figures on the same subdivided curve.
void walk(bool draw,float sleigh,float spacing,
          out float total,out float delayed,
          out vec4 lead,out vec4 rear,out vec4 seat,out float newestAge) {
    total=0.0; delayed=0.0;
    newestAge=2.0;
    lead=vec4(0.0); rear=lead; seat=lead;
    vec4 newer=vec4(0.0), a=newer, b=newer;
    for(int k=63;k>=0;k--) {
        if(k>=umbriel_pointer_count) continue;
        vec4 h=umbriel_pointer_path[k];
        if(k==umbriel_pointer_count-1) { newer=h; a=h; newestAge=h.z; continue; }
        b=h;
        vec4 older=b;
        if(k>0) older=umbriel_pointer_path[k-1];
        float chord=length((b.xy-a.xy)*umbriel_size);
        if(chord>600.0 || a.z>TRAIL_LIFE || total>=MAX_TRAIL) break;
        if(chord>0.01) {
            vec2 previous=a.xy*umbriel_size;
            for(int j=1;j<=6;j++) {
                float t=float(j)/6.0;
                vec2 point=curve(newer,a,b,older,t);
                vec2 v=point-previous;
                float n=length(v);
                float age0=mix(a.z,b.z,float(j-1)/6.0), age1=mix(a.z,b.z,t);
                float usable=min(n,max(0.0,MAX_TRAIL-total));
                vec2 end=previous+v*(usable/max(n,0.001));
                if(age0<FOLLOW_DELAY) delayed=total+usable*clamp((FOLLOW_DELAY-age0)/max(age1-age0,0.001),0.0,1.0);
                if(draw && usable>0.001) {
                    vec2 direction=-v/max(n,0.001);
                    float d0=sleigh-2.0*spacing, d1=sleigh-spacing;
                    if(d0>=total && d0<total+usable) lead=vec4(mix(previous,end,(d0-total)/usable),direction);
                    if(d1>=total && d1<total+usable) rear=vec4(mix(previous,end,(d1-total)/usable),direction);
                    if(sleigh>=total && sleigh<total+usable) seat=vec4(mix(previous,end,(sleigh-total)/usable),direction);
                }
                total+=usable;
                previous=point;
            }
        }
        newer=a; a=b;
    }
}
vec4 deer(vec2 p,float stride) {
    vec3 brown=vec3(0.55,0.27,0.09);
    vec4 c=vec4(0.0);
    for(int j=0;j<2;j++) {
        float x=float(j)*8.0-4.0;
        c=over(c,paint(brown,line(p,vec2(x,0),vec2(x+stride*(j==0?1.0:-1.0),7),1.15)));
    }
    c=over(c,paint(brown,oval(p,vec2(8,4))));
    c=over(c,paint(brown,line(p,vec2(5,-1),vec2(9,-8),2.7)));
    c=over(c,paint(vec3(0.70,0.39,0.17),oval(p-vec2(11,-8),vec2(4.4,2.8))));
    c=over(c,paint(vec3(0.9,0.025,0.035),length(p-vec2(15,-8))-1.6));
    c=over(c,paint(vec3(0.08),length(p-vec2(11,-9))-0.8));
    c=over(c,paint(vec3(0.30,0.16,0.07),line(p,vec2(8,-9),vec2(6,-17),0.8)));
    c=over(c,paint(vec3(0.30,0.16,0.07),line(p,vec2(7,-13),vec2(3,-15),0.7)));
    c=over(c,paint(vec3(1.0,0.76,0.17),line(p,vec2(7,-5),vec2(11,-4),0.9)));
    return c;
}
vec4 cursor(vec2 uv) {
    vec4 source=umbriel_sample(uv);
    if(umbriel_pointer_count<2) return source;
    vec2 p=uv*umbriel_size;
    float total,delayed,age;
    vec4 lead,rear,seat;
    walk(false,0.0,0.0,total,delayed,lead,rear,seat,age);
    if(total<2.0) return source;
    // Keep the team behind the pointer without extrapolating the recorded path.
    float sleigh=min(max(SLEIGH_MIN,delayed),min(total-0.1,MAX_TRAIL-24.0));
    float scale=min(1.0,sleigh/SLEIGH_MIN);
    float spacing=28.0*scale;
    float life=(1.0-smoothstep(0.12,0.40,age))*smoothstep(2.0,16.0,total);
    walk(true,sleigh,spacing,total,delayed,lead,rear,seat,age);

    // Trail particles. Each recorded sample picks one effect type from its seed:
    // dust motes, twinkling star bursts, ember streaks, candy canes or gift boxes.
    vec4 c=vec4(0.0);
    vec3 gold=vec3(1.0,0.84,0.46), ice=vec3(0.82,0.94,1.0), rose=vec3(1.0,0.56,0.66);
    vec3 ember=vec3(1.0,0.45,0.15), red=vec3(0.85,0.05,0.08), white=vec3(1.0,0.97,0.90);
    for(int k=0;k<64;k++) {
        if(k>=umbriel_pointer_count) continue;
        vec4 h=umbriel_pointer_path[k];
        if(h.z>FLAKE_LIFE) continue;
        float seed=fract(sin(float(k)*12.9898)*43758.5453);
        float t=h.z/FLAKE_LIFE;
        float fade=(1.0-smoothstep(0.35,1.0,t))*life;
        vec2 base=h.xy*umbriel_size;

        if(seed<0.5) {
            // Dust mote: spirals outward, sinks and shrinks.
            float a=seed*6.2832+h.z*5.0;
            vec2 center=base+vec2(cos(a),sin(a))*(4.0+26.0*t)+vec2(0.0,t*FLAKE_FALL*0.4);
            float size=(1.7+1.6*seed)*(1.0-0.6*t);
            float twinkle=0.55+0.45*sin(h.z*18.0+seed*31.0);
            vec3 col=mix(gold,ice,step(0.5,fract(seed*7.0)));
            float sp=sparkle(p-center,size)*twinkle;
            c=over(c,vec4(col*sp*fade,sp*fade));
        } else if(seed<0.68) {
            // Star burst: larger sparkle with long rays that pulses in place.
            vec2 center=base+vec2(sin(h.z*3.0+seed*6.0)*12.0,-t*10.0);
            float size=3.5+2.0*fract(seed*13.0);
            float pulse=0.6+0.4*sin(h.z*9.0+seed*20.0);
            float sp=sparkle(p-center,size)*pulse;
            vec3 col=mix(ice,gold,0.5);
            c=over(c,vec4(col*sp*fade,sp*fade));
        } else if(seed<0.80) {
            // Ember streak: a short line that falls and cools from ember to gold.
            vec2 center=base+vec2(sin(seed*40.0)*14.0,t*FLAKE_FALL*0.8);
            vec2 tail=center+vec2(0.0,-6.0-6.0*fract(seed*9.0));
            float ln=ink(line(p,center,tail,0.8))*fade;
            c=over(c,vec4(mix(ember,gold,t)*ln,ln));
        } else if(seed<0.90) {
            // Candy cane: red and white striped hook, tumbling slowly.
            vec2 center=base+vec2(sin(h.z*2.5+seed*7.0)*12.0,t*FLAKE_FALL*0.4);
            float ang=h.z*1.5+seed*6.2832;
            vec2 q=p-center;
            vec2 rq=vec2(cos(ang)*q.x+sin(ang)*q.y,-sin(ang)*q.x+cos(ang)*q.y);
            float stick=ink(line(rq,vec2(0.0,-3.0),vec2(0.0,3.0),0.9));
            float hook=ink(abs(length(rq-vec2(1.6,3.0))-1.6)-0.9)*step(3.0,rq.y);
            float cov=max(stick,hook)*fade;
            vec3 col=mix(red,white,step(0.5,fract((rq.x+rq.y)*0.9)));
            c=over(c,vec4(col*cov,cov));
        } else {
            // Gift box tumbling in the wake of the pointer.
            vec2 center=base+vec2(sin(h.z*2.0+seed*9.0)*10.0,t*FLAKE_FALL*0.3);
            c=over(c,gift(p-center,2.6,seed)*fade);
        }
    }

    // Pointer glow, layered:
    // 1. motion streak along the direction of travel
    // 2. tight warm core with a soft halo, breathing gold to rose
    // 3. six small sparkles orbiting the pointer
    vec2 head=umbriel_pointer*umbriel_size;
    float breath=0.5+0.5*sin(float(umbriel_pointer_count)*0.7);
    if(umbriel_pointer_count>=2) {
        vec2 prev=umbriel_pointer_path[umbriel_pointer_count-2].xy*umbriel_size;
        vec2 v=head-prev;
        float vl=length(v);
        if(vl>0.5) {
            vec2 back=head-normalize(v)*min(vl*2.0,50.0);
            float st=ink(line(p,head,back,0.9))*0.7*life;
            c=over(c,vec4(mix(ice,gold,0.5)*st,st));
        }
    }
    float r=length(p-head);
    vec3 glowCol=mix(gold,rose,breath);
    float core=1.0-smoothstep(3.0,9.0,r);
    float halo=exp(-r*r/260.0)*0.45;
    float g=clamp(core+halo,0.0,1.0)*life;
    c=over(c,vec4(glowCol*g,g));
    for(int i=0;i<6;i++) {
        float oa=float(i)*1.0472+float(umbriel_pointer_count)*0.25;
        vec2 op=head+vec2(cos(oa),sin(oa))*16.0;
        float sp=sparkle(p-op,1.6)*life;
        vec3 oc=0.5+0.5*cos(6.2832*(float(i)/6.0+breath)+vec3(0.0,2.1,4.2));
        c=over(c,vec4(oc*sp,sp));
    }

    for(int i=0;i<3;i++) {
        vec4 pose=lead;
        if(i==1) pose=rear;
        if(i==2) pose=seat;
        if(length(pose.zw)<0.1) continue;
        // Follow the curve's slope while keeping the artwork upright.
        float facing=pose.z<0.0?-1.0:1.0;
        vec2 forward=pose.zw;
        vec2 down=facing*vec2(-forward.y,forward.x);
        vec2 delta=(p-pose.xy)/max(scale,0.02);
        vec2 q=vec2(dot(delta,forward),dot(delta,down));
        if(max(abs(q.x),abs(q.y))>34.0) continue;
        vec4 figure=vec4(0.0);
        if(i<2) figure=deer(q+vec2(0.0,6.0),0.0);
        else {
            figure=over(figure,santa((q+vec2(1.0,17.0))/0.48,0.0));
            figure=over(figure,paint(vec3(0.70,0.015,0.045),oval(q+vec2(2.0,5.0),vec2(16.0,6.0))));
            figure=over(figure,paint(vec3(1.0,0.68,0.15),line(q,vec2(-17.0,3.0),vec2(15.0,3.0),1.3)));
            figure=over(figure,paint(vec3(1.0,0.68,0.15),line(q,vec2(15.0,3.0),vec2(19.0,-2.0),1.3)));
        }
        c=over(c,figure*life);
    }
    c*=smoothstep(4.0,10.0,length((uv-umbriel_pointer)*umbriel_size));
    return vec4(source.rgb*(1.0-c.a)+c.rgb*source.a,source.a);
}
