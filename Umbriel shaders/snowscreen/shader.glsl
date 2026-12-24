// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Barrulus. Original shader.
// Three sparse, periodic particle fields. Flakes stay within their cells,
// avoiding neighbour searches and cell-boundary popping.
const float INTENSITY = 0.65; // 0..1, snow opacity.
const float DENSITY = 0.52; // 0..1, occupied cells.
const float SPEED = 1.0; // Multiplier; try 0.3..1.5. Zero freezes the snow.
const float FLAKE_SCALE = 1.0; // Try 0.7..1.5; clamped to keep flakes within cells.
const float TAU = 6.28318530718;
float snow_hash(vec2 p) {
    p=mod(p,64.0);
    vec3 q=fract(vec3(p.xyx)*vec3(0.1031,0.1030,0.0973));
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float snow_line(vec2 p,vec2 a,vec2 b) {
    vec2 d=b-a;
    return length(p-a-d*clamp(dot(p-a,d)/max(dot(d,d),0.0001),0.0,1.0));
}
float snow_crystal(vec2 p,float size,float phase) {
    float radius=length(p);
    float angle=mod((radius > 0.0 ? atan(p.y,p.x) : 0.0)-phase+TAU/12.0,TAU/6.0)-TAU/12.0;
    vec2 q=vec2(cos(angle),abs(sin(angle)))*radius;
    float d=snow_line(q,vec2(0.0),vec2(size,0.0));
    return min(d,snow_line(q,vec2(size*0.48,0.0),vec2(size*0.78,size*0.25)));
}
vec4 screen(vec2 uv) {
    vec4 source=umbriel_sample(uv);
    vec2 pixel=uv*umbriel_size;
    float t=umbriel_time*max(SPEED,0.0);
    float aa=0.65/max(umbriel_scale,0.01);
    float ice=0.0,shadow=0.0;
    for(int layer=0;layer<3;++layer) {
        float z=float(layer);
        float spacing=72.0+z*44.0;
        float period=spacing*64.0;
        // Wrapping both the field and hash keeps long-running snowfall continuous.
        vec2 flow=vec2(mod(t*(3.0+z*1.5),period)+sin(t*0.18+z)*10.0,
                       mod(t*(12.0+z*13.0),period));
        vec2 grid=(pixel-flow)/spacing;
        vec2 cell=floor(grid);
        float seed=snow_hash(cell+vec2(z*13.0,z*19.0));
        if(seed<clamp(DENSITY,0.0,1.0)) {
            float r=snow_hash(cell+vec2(17.1+z,29.3));
            float s=snow_hash(cell+vec2(41.7,3.9+z));
            vec2 centre=(0.25+0.5*vec2(r,s))*spacing;
            // Sway stays smaller than the margin between the flake and cell edge.
            centre.x+=sin(t*(0.45+z*0.08)+s*TAU)*(2.0+z*1.5);
            vec2 q=fract(grid)*spacing-centre;
            float size=(1.0+z*1.65)*(0.8+0.2*r)*clamp(FLAKE_SCALE,0.5,1.5);
            float range=size+3.0;
            if(dot(q,q)<range*range) {
                float d=length(q);
                float body=1.0-smoothstep(size*0.25,size+aa,d);
                if(layer==2) {
                    float line=snow_crystal(q,size,r*TAU+t*(s-0.5)*0.4);
                    body=1.0-smoothstep(0.30,0.30+aa,line);
                }
                ice=max(ice,body*(0.45+z*0.25));
                shadow=max(shadow,(1.0-smoothstep(size,size+1.5+aa,d))*0.12);
            }
        }
    }
    float strength=clamp(INTENSITY,0.0,1.0);
    vec3 colour=mix(source.rgb,vec3(0.26,0.37,0.47)*source.a,shadow*strength);
    colour=mix(colour,vec3(0.91,0.97,1.0)*source.a,ice*strength);
    return vec4(colour,source.a);
}
