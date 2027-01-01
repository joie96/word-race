#version 450
// Repack the colour, silhouette, normal and surface response of scanned
// leaves in a shared branch chart. Only the small offline importer uses
// the four source maps. Output #0 is sRGB + cutout, #1 is slope, AO, gloss.
layout(local_size_x=8,local_size_y=8) in;
layout(set=0,binding=0,std430) writeonly buffer Sheet {uint pixels[];};
struct Item {vec4 pose;vec4 leaf;vec4 rect;};
layout(set=0,binding=1,std430) readonly buffer Foliage {Item entries[];};
layout(set=0,binding=2,std430) readonly buffer Groups {ivec2 tiles[];};
layout(set=0,binding=3,std430) readonly buffer Lookup {int refs[];};
layout(set=0,binding=4,std430) readonly buffer Material {uint scan[];};
layout(push_constant,std430) uniform Push {ivec4 region;};

#define SCAN_SIZE 4096

vec4 sample_at(int offset,int layer){
    return unpackUnorm4x8(scan[layer*SCAN_SIZE*SCAN_SIZE+offset]);
}

vec4 visible(ivec2 block,vec2 uv,out vec4 relief) {
    vec3 out_rgb=vec3(0.);
    vec2 d=vec2(0.);
    float out_alpha=0., z=-1., masks=0., ao=0., roughness=.67;
    ivec2 span=tiles[block.y*region.y+block.x];
    for(int k=0;k<span.y;k++) {
        Item b=entries[refs[span.x+k]];
        vec2 rel=uv-b.pose.xy;
        vec2 v=b.pose.zw;
        float t=dot(v,rel)/dot(v,v);
        if(t<0. || t>=1.)continue;
        vec2 axis=v*inversesqrt(dot(v,v));
        vec2 facing=vec2(-axis.y,axis.x);
        float s=b.leaf.y+dot(facing,rel)/b.leaf.x;
        #ifdef PALM
        // Curled blades follow the main rib without a straight sawtooth edge.
        if(b.rect.z>0. && (uv.x<.5 || uv.y<.5))s-=(.21+b.leaf.w*.215)*t*(1.-t)*3.3;
        #endif
        if(s<0. || s>=1.)continue;
        if(b.rect.z==0.) {
            #ifdef PALM
            float halfwidth=.5-(b.leaf.z>.7?.013:.137)*t;
            if(abs(s-b.leaf.y)>halfwidth)continue;
            #else
            if(s>b.leaf.y+.5-.21*t || s<b.leaf.y-.5+.21*t) continue;
            #endif
            float age=1.-abs(2.*s-1.);
            if(b.leaf.z>=z) {
                out_rgb=mix(vec3(.227,.118,.049),vec3(.598,.436,.171),age);
                #ifndef PALM
                out_rgb=mix(vec3(.132,.247,.038),vec3(.385,.552,.121),age);
                #endif
                d=.49*facing*(2.*s-1.);
                ao=.87;
                z=b.leaf.z;
                out_alpha=1.;
                roughness=.72;
            }
            continue;
        }
        ivec2 p=ivec2(b.rect.xy+vec2(s,1.-t)*b.rect.zw);
        p=clamp(p,ivec2(0),ivec2(SCAN_SIZE-1));
        int offset=p.x+p.y*SCAN_SIZE;
        float a=sample_at(offset,1).r;
        if(a<.01)continue;
        float fold=abs(2.*s-1.);
        float layer=b.leaf.z+.06*t-.013*fold;
        masks+=a;
        if(layer<z && out_alpha>.48)continue;
        vec3 color=sample_at(offset,0).rgb;
        vec2 slope=sample_at(offset,2).xy*2.-1.;
        vec2 arm=sample_at(offset,3).xy;
        float young=b.leaf.w;
        // A broad fold separates neighbouring leaves in backlight. The
        // sharpened midrib and all small veins are from the captured normals.
        d=mat2(facing,axis)*(slope*.83+vec2(sign(.5-s)*(.116+.117*fold),.25*(t-.3)));
        vec3 palette=mix(vec3(.789,1.08,1.39),vec3(1.33,1.42,1.21),young);
        #ifndef PALM
        palette*=vec3(1.11,1.32,1.27);
        #endif
        #ifdef PALM
        palette*=vec3(.801,1.093,.912);
        #endif
        vec3 pigment=color*palette;
        pigment.g=max(pigment.g,1.053*pigment.r);
        pigment+=vec3(.012,.036,.056);
        float contour=.925+.133*t+.14*(s>.5?1.:-.33)*young-.063*fold;
        out_rgb=pigment*contour;
        z=layer;
        ao=arm.r;
        roughness=arm.g;
        out_alpha=max(a,out_alpha);
    }
    float contact=clamp((masks-1.)*.104,0.,.31);
    ao*=.878+.18*max(0.,z)-.37*contact;
    out_rgb*=1.-contact;
    relief=vec4(clamp(.5+.5*d*vec2(1.,-1.),.018,.982),ao,1.-roughness);
    return vec4(min(vec3(.975),out_rgb),out_alpha);
}

void main(){
    ivec2 pixel=ivec2(gl_GlobalInvocationID.xy);
    ivec2 offset=pixel+ivec2(0,region.z);
    ivec2 block=offset*region.y/region.x;
    vec2 uv=(vec2(offset)+.5)/float(region.x);
    vec4 slopes;
    vec4 color=visible(block,uv,slopes);
    int i=pixel.x+pixel.y*region.x;
    pixels[i]=packUnorm4x8(color);
    pixels[i+region.w*region.x]=packUnorm4x8(slopes);
}
