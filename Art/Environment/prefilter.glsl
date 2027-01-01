#version 450
// Convolve the six HDR captures in linear radiance, across both cube
// edges and the folds of the octahedron. Only the offline baker uses this
// pipeline. The racing shaders read the prefiltered levels directly.
layout(local_size_x = 8, local_size_y = 8) in;
layout(set=0, binding=0, std430) readonly buffer Exposures {
    uvec2 pixels[];
};
layout(set=0, binding=1, std430) writeonly buffer Tile {
    uint output_words[];
};
layout(push_constant, std430) uniform Map {
    int width;
    int side;
    int mip;
    int offset;
} params;

const float TAU = 6.28318530718;

// Camera directions in bake_light.gd, right, left, up, down, -Z, +Z.
// Looking up and down the camera uses -Z as its vertical reference.
vec3 lookup(vec3 d) {
    vec3 n=abs(d);
    vec2 uv;
    int face;
    if(n.x>=max(n.y,n.z)){
        face=d.x>0.?0:1;
        uv=vec2(d.x>0.?d.z:-d.z,-d.y)/n.x;
    }else if(n.y>=n.z){
        face=d.y>0.?2:3;
        uv=vec2(d.y>0.?-d.x:d.x,d.z)/n.y;
    }else{
        face=d.z<0.?4:5;
        uv=vec2(d.z<0.?d.x:-d.x,-d.y)/n.z;
    }
    ivec2 p=clamp(ivec2((uv*.5+.5)*float(params.side)),ivec2(0),ivec2(params.side-1));
    uvec2 halves=pixels[(face*params.side+p.y)*params.side+p.x];
    vec3 c=max(vec3(unpackHalf2x16(halves.x),unpackHalf2x16(halves.y).x),vec3(0));
    // A very small solar disc is also evaluated by the direct light.
    // Preserve its colour and keep tiny bulbs from flashing between probes.
    float hi=max(c.x,max(c.y,c.z));
    float tail=max(0.,hi-2.16);
    return c*((hi-tail+tail/(1.+tail*.278))/max(hi,.00001));
}

vec3 aim(vec2 f) {
    vec3 d=vec3(f.x,1.-dot(abs(f),vec2(1.)),f.y);
    if(d.y<0.) d.xz=(1.-abs(d.zx))*mix(vec2(-1.),vec2(1.),step(vec2(0.),f));
    return normalize(d);
}

vec3 average(vec2 origin,float step_size) {
    // Stratified sampling for the mirror level. It remains sharp enough
    // for windscreens, polished mouldings and tiny insets along the rims.
    vec3 acc=vec3(0.);
    for(int y=0;y<4;y++) for(int x=0;x<4;x++)
        acc+=lookup(aim(origin+(vec2(x,y)+.5)*(.25*step_size)));
    return acc/16.;
}

vec3 convolve(vec3 n) {
    vec3 u=normalize(cross(abs(n.y)>.915?vec3(1.,0.,0.):vec3(0.,1.,0.),n));
    vec3 v=cross(n,u);
    // Mips 1..5 are GGX prefilters. Mip 6 is an irradiance estimate.
    // The final texel is the spherical average. These are angular kernels,
    // so increasing the resolution never sharpens a matte surface.
    float alpha[6]=float[6](.0,.021,.054,.107,.194,.366);
    int level=params.mip;
    bool sphere=level==7;
    bool diffuse=level==6;
    float a=alpha[min(5,level)];
    int count=level==1?48:(level==2?112:(level==3?256:(level==4?768:4096)));
    vec3 sum=vec3(0.);
    float weight=0.;
    for(int i=0;i<count;i++){
        float f=(float(i)+.5)/float(count);
        float angle=TAU*fract(float(i)*.61803398875);
        float z;
        if(sphere)z=1.-2.*f;
        else if(diffuse)z=sqrt(1.-f);
        else z=2.*(1.-f)/(1.+(a*a-1.)*f)-1.;
        float s=sqrt(max(.0,1.-z*z));
        float w=sphere||diffuse?1.:max(.0,z);
        vec3 ray=n*z+(u*cos(angle)+v*sin(angle))*s;
        sum+=w*lookup(ray);
        weight+=w;
    }
    return sum/max(.001,weight);
}

void main() {
    ivec2 cell=ivec2(gl_GlobalInvocationID.xy);
    if(any(greaterThanEqual(cell,ivec2(params.width))))return;
    float step_size=2./float(params.width);
    vec2 origin=vec2(cell)*step_size-1.;
    vec3 energy=params.mip==0?average(origin,step_size):convolve(aim(origin+step_size*.5));
    vec3 code=log(1.+6.*energy)/3.59155;
    output_words[params.offset+cell.y*params.width+cell.x]=packUnorm4x8(vec4(code,1.));
}
