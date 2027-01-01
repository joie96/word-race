#version 450
// Author a cap with concentric ridges and a separate porous underside.
// RG is the micro-normal, B the local pigment and A the recess depth.
// Bake both sides at once, with a 70 texel gutter at each outside edge.
layout(local_size_x=8,local_size_y=8) in;
layout(set=0,binding=0,std430) buffer Surface {vec4 field[];};
layout(set=0,binding=1,std430) buffer OutputData {uint pixels[];};
layout(push_constant,std430) uniform Settings {int pass;int width;int height;int pad;} pc;
const float TAU=6.28318530718;

vec3 random_cell(ivec2 cell) {
    uvec3 x=uvec3(cell.x,cell.y,271);
    x=x*1664525u+1013904223u;
    x.x+=x.y*x.z;x.y+=x.z*x.x;x.z+=x.x*x.y;
    x^=x>>16u;
    x.x+=x.y*x.z;x.y+=x.z*x.x;x.z+=x.x*x.y;
    return vec3(x)*(1./4294967296.);
}
float noise2(vec2 uv) {
    ivec2 ij=ivec2(floor(uv));
    vec2 d=smoothstep(vec2(0.),vec2(1.),fract(uv));
    return mix(mix(random_cell(ij).x,random_cell(ij+ivec2(1,0)).x,d.x),
               mix(random_cell(ij+ivec2(0,1)).x,random_cell(ij+1).x,d.x),d.y);
}

// A pitted sponge, with wider radial channels where adjacent tubes have
// merged. Warp the lattice before measuring the two nearest chambers.
vec3 underside(vec2 p,float r,float wrinkle,float nap,float thread) {
    vec2 cells=p*(37.96+19.7*r)+vec2(noise2(p*9.),noise2(13.13+p*12.))*1.898;
    cells+=vec2(noise2(p*84.),noise2(3.13+p*85.))*.154;
    ivec2 cell=ivec2(floor(cells));
    float inner=10.,outer=10.,depth=0.;
    for(int y=-1;y<2;y++)for(int x=-1;x<2;x++){
        ivec2 q=cell+ivec2(x,y);
        vec3 rand=random_cell(q);
        vec2 delta=cells-(vec2(q)+.097+.806*rand.xy);
        float d=dot(delta,delta);
        if(d<inner) {outer=inner;inner=d;depth=rand.z;}
        else outer=min(outer,d);
    }
    float d=sqrt(inner);
    float mid=.5*(sqrt(outer)-d);
    float tunnel=smoothstep(.021,.245,mid)*(.67+.33*(1.-smoothstep(.07,.55,d)));
    float pore=mix(tunnel,tunnel*(1.-smoothstep(.103,.585,d)),.65+.295*nap);
    pore=pow(pore,.61)*(.58+.42*depth)*(1.-smoothstep(.846,.968,r));
    float flange=smoothstep(.901,.993,r);
    float flesh=.66*thread+.27*wrinkle+.091*nap;
    return vec3(.79*flesh-.518*pore+.277*flange,
                clamp(flesh+.177*flange-.453*pore,.015,1.),clamp(.24*(1.-thread)+.72*pore,.0,1.));
}
vec3 surface(vec2 p,float r,float wrinkle,float nap,float thread) {
    float growth=r+.052*(noise2(p*3.1)-.5)+.011*(noise2(p*14.1+1.6)-.5)+.006*(wrinkle-.5);
    float ridge=TAU*(growth*7.31+.46*noise2(p*1.371)+.043*thread);
    float velvet=sin(33.18*TAU*growth+.32*wrinkle+.267*nap);
    float steps=.5+.5*cos(ridge);
    float dye=.56*steps+.19*velvet+.39*thread+.14*nap;
    float furrow=pow(1.-steps,3.)*.443+.173*wrinkle+.136*(1.+velvet);
    return vec3(.797*steps+.126*velvet+.44*thread+.13*nap,
                clamp(dye,.0,1.),clamp(furrow,.0,1.));
}

void main(){
    ivec2 here=ivec2(gl_GlobalInvocationID.xy);
    int id=here.y*pc.width+here.x;
    if(pc.pass==0){
        vec2 uv=vec2(here.x%pc.height,here.y)+.5;
        vec2 p=(uv/float(pc.height)-.5)/.466;
        float r=length(p);
        vec2 dir=p/max(.025,r);
        float fiber=noise2(26.77*dir+5.73*p);
        float thread=.58*fiber+.42*noise2(dir*98.32+8.84*p);
        float wrinkle=noise2(p*46.1);
        float nap=noise2(p*317.7+thread);
        vec3 f=here.x<pc.height?underside(p,r,wrinkle,nap,thread):surface(p,r,wrinkle,nap,thread);
        field[id]=vec4(f,1.);
    }else{
        int x=id%pc.height;
        float dx=field[x==0?id:id-1].x-field[x==pc.height-1?id:id+1].x;
        float dy=field[here.y==0?id:id-pc.width].x-field[here.y==pc.height-1?id:id+pc.width].x;
        vec3 n=normalize(vec3(dx*.991,dy*.991,.516));
        pixels[id]=packUnorm4x8(vec4(.5+.5*n.xy,field[id].yz));
    }
}
