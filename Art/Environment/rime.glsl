#version 450
// Accumulate snow on the actual shape of the scanned fir sprays. The two
// blurred fields follow the big cushions and the smaller fingers between
// needles. Each dispatch owns a single sealed 1024 px chart.
layout(local_size_x=8,local_size_y=8) in;
layout(set=0,binding=0,std430) readonly buffer Firs {uint needles[];};
layout(set=0,binding=1,std430) readonly buffer Powder {uint snow[];};
layout(set=0,binding=2,std430) buffer Weight {vec4 weight[];};
layout(set=0,binding=3,std430) buffer Drift {vec4 drift[];};
layout(set=0,binding=4,std430) buffer Relief {vec2 layer[];};
layout(set=0,binding=5,std430) writeonly buffer Finish {uint rgba[];};
layout(push_constant,std430) uniform Push {int column; int row; int pass_id; int size;};
const int side=1024;
const int grid=256;

int texel(ivec2 p){return p.x+side*p.y;}
int cell(ivec2 p){return p.x+grid*p.y;}
vec4 branch(ivec2 p){
    ivec2 offset=ivec2(2+column%2,row)*side;
    if(column>1)p.x=side-1-p.x;
    ivec2 q=p+offset;
    return unpackUnorm4x8(needles[q.x+size*q.y]);
}
vec4 channel(ivec2 p,int kind){
    ivec2 q=p+ivec2(column,row)*side;
    if(kind==2)q/=2;
    return unpackUnorm4x8(snow[kind*size*size+q.x+q.y*(kind==2?size/2:size)]);
}
vec4 band(ivec2 p){return weight[cell(clamp(p,ivec2(0),ivec2(grid-1)))];}
vec4 densities(ivec2 p){
    vec2 uv=vec2(p)*.25-.375;
    ivec2 q=ivec2(floor(uv));
    vec2 d=fract(uv);
    vec4 left=mix(band(q),band(q+ivec2(0,1)),d.y);
    vec4 right=mix(band(q+ivec2(1,0)),band(q+ivec2(1)),d.y);
    return mix(left,right,d.x);
}
vec2 height_at(ivec2 p){return layer[texel(clamp(p,ivec2(0),ivec2(side-1)))];}

void main(){
    ivec2 p=ivec2(gl_GlobalInvocationID.xy);
    if(pass_id==0){
        float mass=0.;
        for(int i=0;i<4;i++)for(int j=0;j<4;j++)mass+=branch(4*p+ivec2(i,j)).a;
        weight[cell(p)]=vec4(mass*.0625);
        return;
    }
    if(pass_id<3){
        vec4 sum=vec4(0.);
        vec4 scale=vec4(0.);
        const vec4 sigma=vec4(26.,10.1,3.8,1.08);
        for(int k=-71;k<=71;k++){
            ivec2 q=p+(pass_id==1?ivec2(k,0):ivec2(0,k));
            vec4 factor=exp(vec4(-.5*float(k*k))/(sigma*sigma));
            scale+=factor;
            if(any(lessThan(q,ivec2(0)))||any(greaterThanEqual(q,ivec2(grid))))continue;
            sum+=(pass_id==1?weight[cell(q)]:drift[cell(q)])*factor;
        }
        if(pass_id==1)drift[cell(p)]=sum/scale;
        else weight[cell(p)]=sum/scale;
        return;
    }
    vec2 uv=(vec2(p)+.5)/float(side);
    vec4 colour=channel(p,0);
    float white=dot(colour.rgb,vec3(.2126,.7152,.0722));
    vec4 chalk=channel(p,2);
    vec2 grain=channel(p,1).rg*2.-1.;
    vec4 b=branch(p);
    vec4 d=densities(p);
    if(pass_id==3){
        vec2 st=(uv-.5)*vec2(1.93,2.);
        float curve=1.-dot(st,st);
        float spine=smoothstep(.02,.59,curve);
        float load=fract(.473*float(row)+.281*float(column));
        float falls=.087+.059*load;
        // The large and fine accumulations keep different light profiles.
        // Leave small open pockets on the windward edges of each bough.
        float buildup=.66*d.r+.177*d.g+.098*d.b+.054*d.a+(.097+.031*load)*spine;
        float margin=min(min(uv.x,1.-uv.x),min(uv.y,1.-uv.y));
        float guard=smoothstep(.017,.106,margin);
        vec2 bend=vec2(.082*sign(float((row+column)%2)-.5),-.106);
        vec4 flank=densities(p+ivec2(bend*float(side)));
        float leeward=smoothstep(.03,.31,flank.r*.72+.28*flank.g);
        float ledge=(buildup+.059*leeward)*guard;
        float powder=clamp((white-.731)*.31,-.061,.071)+.012*grain.x;
        float edge=ledge+powder*(.414+.73*smoothstep(.022,.18,d.y))-.098+.022*load;
        float alpha=smoothstep(-.032,.053,edge);
        float support=smoothstep(.014,.22,d.g)*smoothstep(.012,.036,margin);
        alpha=max(alpha,.82*b.a*support);
        float mound=clamp(ledge*1.35+.073-.12*load,0.,1.);
        float body=sqrt(max(.0,mound-.042))*guard;
        float h=falls*body+.029*smoothstep(.052,.51,d.g)+.009*smoothstep(.08,.65,d.b)+.022*spine;
        layer[texel(p)]=vec2(h,alpha);
        return;
    }
    vec2 surface=height_at(p);
    float rim=smoothstep(.062,.139,surface.x);
    float core=smoothstep(.031,.37,d.g);
    float cover=smoothstep(.056,.178,surface.x);
    float nest=clamp((d.r-d.g)*2.8,-1.,1.);
    float fleck=smoothstep(.14,.81,b.a)*smoothstep(.027,.19,d.y)*(1.-smoothstep(.11,.26,d.r));
    vec3 base=mix(vec3(.679,.813,.917),vec3(.988,.993,1.),rim);
    base*=clamp(.476+.707*white,.74,1.11)*(.958+.068*core-.031*nest);
    base=mix(base,vec3(.373,.566,.593)+b.rgb*.38,.72*fleck);
    vec2 delta=vec2(height_at(p+ivec2(2,0)).x-height_at(p-ivec2(2,0)).x,
                    height_at(p+ivec2(0,2)).x-height_at(p-ivec2(0,2)).x);
    vec2 tangent=vec2(-1.,1.)*float(side)*delta*.25;
    vec3 n=normalize(vec3(tangent*.436+grain*.396,1.));
    float ao=clamp(.73+.073*chalk.r+.188*cover-.081*nest,0.,1.);
    float rough=.588+.234*chalk.g+.097*core;
    rgba[texel(p)]=packUnorm4x8(vec4(base,surface.y));
    rgba[side*side+texel(p)]=packUnorm4x8(vec4(n.rg*.5+.5,ao,clamp(rough,0.,1.)));
}
