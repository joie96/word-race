#version 450
// Bake the actual scans into one 4K colour/cutout and one matching
// tangent/AO/sheen texture. No source charts or compute work in a race.
layout(local_size_x=8,local_size_y=8) in;
layout(set=0,binding=0,std430) writeonly buffer Sheet {uint pixels[];};
layout(set=0,binding=1,std430) readonly buffer Material {uint scan[];};
layout(push_constant,std430) uniform Push {int family; int size; int w; int h;};

struct Finish {vec3 rgb; vec2 slope; float alpha; float ao; float wax;};
vec4 channel(ivec2 p,int layer) {
    p=clamp(p,ivec2(0),ivec2(size-1));
    return unpackUnorm4x8(scan[layer*size*size+p.y*size+p.x]);
}
vec2 right(vec2 d){ return vec2(d.y,-d.x); }
vec2 ccw(vec2 d){ return vec2(-d.y,d.x); }
float mixseed(int i) {
    uint n=uint(i)*9878837u+17619u;
    n=1219939391u*(n^(n>>11u));
    return float((n^(n>>18u))&65535u)*(1./65536.);
}

// Stem and tip locations, in pixels of the individual CC0 charts.
const vec4 rounded[6] = vec4[](
    vec4(946,3043,289,3290),vec4(806,3618,303,3817),vec4(1523,850,966,854),
    vec4(1688,1880,969,1785),vec4(1731,2328,1041,2405),vec4(1749,2867,1120,2965));
// Tree Small has dilated RGB and alpha outside its islands. Keep the
// measured in-mesh envelope of each leaf, sampled along its main vein.
const float upper[] = float[](
    1,8,15,19,23,25,26,27,27,26,25,22,19,15,12,7,0,
    1,8,13,18,20,24,26,27,26,26,24,23,20,17,13,7,0,
    2,7,12,17,20,23,26,27,27,28,27,26,24,21,16,10,0,
    2,9,14,20,24,27,29,30,31,31,30,28,26,23,18,9,0,
    2,7,13,17,21,24,27,28,28,29,28,26,24,20,15,8,0,
    0,0,6,9,10,12,13,14,14,14,13,12,11,9,7,3,0);
const float lower[] = float[](
    1,6,9,15,18,21,23,25,26,25,24,23,21,19,14,7,0,
    1,6,5,12,18,22,24,27,28,28,27,26,24,20,16,9,0,
    0,5,8,10,11,14,18,19,20,20,20,18,17,15,12,7,0,
    0,5,8,11,15,18,19,19,19,18,16,14,10,7,6,3,0,
    0,0,13,16,21,24,25,25,25,24,22,20,18,14,10,5,0,
    2,8,15,21,24,26,28,29,29,29,28,26,24,20,15,8,0);
const vec4 island[6]=vec4[](
    vec4(562,803,542,40),vec4(1541,848,1438,40),vec4(846,740,816,61),
    vec4(1221,744,1229,99), vec4(652,2047,573,1179),vec4(1016,2047,1030,1232));
const vec4 tooth[4]=vec4[](
    vec4(576,1215,425,318),vec4(3364,1549,3224,521),
    vec4(2431,1616,2325,63),vec4(3332,3109,3517,1609));

// The remaining scan has a skewed petiole. Clip only neighbouring
// UV islands. The cut between the teeth follows the real opacity.
const float serrated_l[] = float[](
    2,1,5,8,15,22,28,30,28,27,26,23,18,16,11,7,0,
    2,1,0,0,3,9,16,22,24,23,22,19,18,14,10,6,0,
    0,2,6,18,35,36,38,35,31,31,27,23,19,14,8,4,0,
    2,2,2,6,18,27,32,32,30,25,24,22,19,14,9,5,0);
const float serrated_r[] = float[](
    2,3,7,15,23,31,33,32,31,26,26,22,18,14,8,5,0,
    2,4,4,5,11,18,26,30,30,28,24,23,19,14,9,4,0,
    2,1,0,8,20,26,27,26,25,24,23,22,18,14,9,5,0,
    1,1,1,4,10,18,21,25,25,23,21,17,15,13,7,3,1);

void blade(vec2 z,vec2 a,vec2 v,float width,int key,bool flip,float light,inout Finish f) {
    vec2 d=normalize(v);
    float t=dot(z-a,v)/dot(v,v);
    if(t<0. || t>=1.)return;
    float mirror=flip?-1.:1.;
    float s=dot(z-a,right(d))*mirror/width;
    if(abs(s)>.741)return;
    int j=key%(family==2?4:6);
    vec4 q=family==0?rounded[j]:(family==1?island[j]:tooth[j]);
    vec2 axis=q.zw-q.xy;
    // Follow the centre of the petiole up to the broader limb. A short
    // basal collar connects the cut end to the new shoot.
    bool serrated=family==2;
    float collar=serrated?.246:.196;
    float radius=(serrated?.022:.021)*(1.-.273*t/collar);
    if(t<collar && abs(s)<radius) {
        f.alpha=1.;
        f.rgb=mix(vec3(.413,.333,.105),vec3(.266,.463,.126),t/collar);
        f.ao=.853;
        f.slope=.29*(s/radius)*right(d)*mirror;
    }
    float x=s;
    if(family==0){
        x*=.553;
        float u=t*16.;
        int i=j*17+min(15,int(u));
        float low=-mix(upper[i],upper[i+1],fract(u))*.01;
        float high=mix(lower[i],lower[i+1],fract(u))*.01;
        if(x<low||x>high || abs(x)>.016+1.04*t)return;
    }else if(family==1){
        x*=.413;
        if(abs(x)>.279)return;
    }else{
        x*=.79;
        if(j==1)x+=.033*smoothstep(.012,.139,t)*(1.-smoothstep(.24,.56,t));
        float u=t*16.;
        int i=j*17+min(15,int(u));
        float low=-mix(serrated_l[i],serrated_l[i+1],fract(u))*.01;
        float high=mix(serrated_r[i],serrated_r[i+1],fract(u))*.01;
        float slack=.012+.029*smoothstep(.15,.26,t)*(1.-smoothstep(.86,1.,t));
        if(x<low-slack || x>high+slack)return;
    }
    vec2 lookup=q.xy+axis*t+ccw(axis)*x;
    if(family==1){
        // Keep the remaining two partial scans out of the selected chart.
        float left[6]=float[](334.,1413.,733.,1047.,437.,858.);
        float far[6]=float[](701.,1680.,997.,1337.,735.,1157.);
        if(lookup.x<left[j]||lookup.x>far[j])return;
    }
    // Island leaf rectangles were charted in the 2K coordinate system.
    ivec2 px=ivec2(lookup*(family==1?2.:1.));
    float a0=channel(px,1).r;
    if(a0<.29)return;
    vec3 leaf=channel(px,0).rgb;
    float height=mix(.39,1.079,t)+.119*(1.-abs(s));
    float luma=dot(leaf,vec3(.2126,.7152,.0722));
    float value=luma/(family==0?.424:(family==1?.329:.528));
    float mid=max(0.,1.-abs(21.3*s));
    vec3 shade=mix(vec3(.103,.384,.251),vec3(.449,.643,.179),light);
    vec3 pigment=shade*clamp(value,.45,1.39);
    float edge=clamp(.19*abs(s)+.247*float(s>.0),.0,.38);
    vec3 guide=leaf*vec3(.84,1.17,1.14);
    f.rgb=mix(pigment,guide,.21)*(.779+.332*height-.309*edge);
    f.rgb+=mid*vec3(.122,.091,.024)*(.83-.56*t);
    vec2 n=channel(px,2).xy*2.-1.;
    mat2 local=mat2(normalize(axis)*vec2(1.,-1.),ccw(normalize(axis))*vec2(1.,-1.));
    vec2 groove=transpose(local)*n;
    vec2 ridge=vec2(.31*(t-.46),sign(s)*(.159+.18*abs(s)-mid*.287));
    f.slope=mat2(d,right(d)*mirror)*(groove*1.03+ridge);
    vec2 arm=channel(px,3).rg;
    f.ao=arm.r*(.735+.265*smoothstep(-.05,.48,t));
    f.wax=.134+.81*(1.-arm.g);
    f.alpha=max(f.alpha,a0);
}

// The two intact Jacaranda branches are on opposite sides of the scan.
void bipinnate(vec2 z,int variant,inout Finish f) {
    vec2 p;
    if(variant==0){
        p=vec2(611.+z.y*3508.,992.+z.x*4036.-74.*(1.-smoothstep(.025,.236,z.y)));
        if(p.y>1986. || p.y<49. || p.x<646.)return;
        if(p.y>1288. && p.x<(p.y<1440.?1122.:(p.y<1631.?1459.:1658.)))return;
    }else{
        p=vec2(4143.-z.y*3261.,3254.-z.x*3756.+31.*(1.-smoothstep(.012,.158,z.y)));
        if(p.y<2380. || p.y>4088. || p.x<986. || p.x>4067.)return;
        if(p.x<1764. && p.y<(p.x<1303.?2708.:2541.))return;
    }
    ivec2 px=ivec2(p);
    vec3 leaf=channel(px,0).rgb;
    float alpha=channel(px,1).r;
    if(alpha<.28)return;
    vec2 arm=channel(px,3).rg;
    float tint=clamp(.24+.54*z.y+.43*z.x,.0,1.);
    f.rgb=leaf*mix(vec3(.556,1.036,1.47),vec3(.887,1.173,.96),tint)+vec3(.029,.074,.056);
    vec2 n=channel(px,2).xy*2.-1.;
    f.slope=vec2(-n.y,n.x)*(variant==0?1.:-1.);
    f.ao=arm.r;
    f.wax=.145+.765*(1.-arm.g);
    f.alpha=max(f.alpha,alpha);
}

Finish sprig(vec2 pos,int variant){
    vec2 z=vec2((pos.x-.5)*.5,1.-pos.y);
    Finish f=Finish(vec3(0.),vec2(0.),0.,1.,.31);
    if(abs(z.x)>.244 || z.y<.012 || z.y>.987)return f;
    if(family==3){
        bipinnate(z,variant,f);
        return f;
    }
    float radius=.00986-.00561*z.y;
    if(abs(z.x)<radius && z.y<.762){
        float curve=z.x/radius;
        f.rgb=mix(vec3(.255,.117,.037),vec3(.513,.521,.177),z.y)+.064*(1.-abs(curve));
        f.slope=vec2(.539*curve,.0);
        f.ao=.93; f.wax=.309; f.alpha=1.;
    }
    int start=13*variant+family*43;
    for(int k=0;k<6;k++){
        int id=start+k*11;
        float side=(k%2==0?1.:-1.);
        float lift=.113+mixseed(id)*.046;
        float t=.085+.232*float(k/2)+(mixseed(id+1)-.5)*.039;
        float length_x=.175+.048*mixseed(id+2);
        if(k>3)length_x*=.876;
        vec2 v=vec2(side*length_x,lift);
        float width=.143+mixseed(id+9)*.031;
        if(family==1)width*=.836;
        if(family==2)width*=1.067;

        if(z.x*side<0.)continue;
        float light=clamp(.187+.17*float(k/2)+.55*mixseed(id+4)-.163*variant,0.,1.);
        blade(z,vec2(0,t),v,width,id,side<0.,light,f);
    }

    blade(z,vec2(0,.72),vec2((variant==1?.032:-.021),.253),.134,start+3,variant==0,.823-.34*variant,f);
    return f;
}

void main(){
    ivec2 p=ivec2(gl_GlobalInvocationID.xy);
    vec2 pos=(vec2(p.x,p.y%(h/2))+.5)/vec2(w,h/2);
    // Four coverage samples at the source stage keep thin leaf stems
    // continuous. RGB and relief are filtered with their mask as weight.
    vec3 rgb=vec3(0.);
    vec2 slope=vec2(0.);
    float ao=0.,wax=0.,a=0.;
    for(int s=0;s<4;s++){
        vec2 o=(vec2(float(s%2),float(s/2))-.5)*.5/vec2(w,h/2);
        Finish f=sprig(pos+o,p.y/(h/2));
        rgb+=f.rgb*f.alpha;
        slope+=f.slope*f.alpha;
        ao+=f.ao*f.alpha;
        wax+=f.wax*f.alpha;
        a+=f.alpha;
    }
    float b=1./max(.0001,a);
    int i=p.x+p.y*w;
    pixels[i]=packUnorm4x8(vec4(min(rgb*b,vec3(.927)),.25*a));
    pixels[i+w*h]=packUnorm4x8(a>.01?vec4(.5+.5*slope*b,ao*b,wax*b):vec4(.5,.5,.882,.338));
}
