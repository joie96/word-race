#version 450
// Pack Pine Tree 01 and Fir Tree 01 into one 4K atlas. Every cell follows
// the existing tevy branch orientation, including the radial pine sprays.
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

// From base to tip, in the coordinates of the source opacity maps.
// Each trunk collar overlaps its first needle by a few pixels.
const vec4 stem[6]=vec4[](
    vec4(554,1806,425,180),vec4(2671,1944,3835,1579),
    vec4(1979,3174,2045,1637),vec4(3232,3398,3449,1852),
    vec4(3310,1508,3393,164),vec4(1251,1274,1186,191));
const int limits[192]=int[](
    303,659,184,815,166,902,145,867,142,864,144,871,149,810,236,733,218,675,218,722,464,660,375,636,403,597,537,595,530,593,526,589,
    1868,1960,1817,1907,1688,1938,1556,2015,1557,2055,1507,2026,1466,2060,1435,2120,1417,2124,1458,2037,1524,2020,1445,2083,1398,2046,1403,2077,1497,2105,1483,2079,
    1996,2113,1968,2103,1531,2091,1518,2077,1549,2557,1507,2643,1248,2619,1266,2552,1336,2492,1325,2365,1386,2303,1613,2182,1812,2058,1852,2055,1860,2065,1893,2036,
    3337,3506,2899,3527,2872,3455,2866,3435,2893,3422,2967,3412,2966,3387,2999,3924,2594,3913,2597,3840,2652,3742,2759,3653,2834,3561,2996,3425,3059,3327,3161,3291,
    3365,3485,3334,3482,3334,3490,3325,3487,3308,3485,2729,3835,2669,3843,2688,3805,2748,3791,2851,3707,3006,3635,3150,3516,3251,3421,3213,3408,3214,3412,3251,3367,
    1123,1236,1128,1257,1130,1267,1169,1268,941,1757,849,1747,771,1681,772,1707,921,1652,1010,1477,1170,1334,1171,1349,1182,1362,1163,1365,1170,1358,1210,1300);
const ivec2 extent[6]=ivec2[](ivec2(180,1810),ivec2(2668,3836),ivec2(1637,3177),
    ivec2(1852,3401),ivec2(164,1511),ivec2(191,1277));

void shoot(vec2 z,vec2 start,vec2 v,int j,float factor,float light,bool reverse,inout Finish f) {
    vec2 d=normalize(v);
    float t=dot(z-start,v)/dot(v,v);
    if(t<0. || t>=1.)return;
    float mirror=reverse?-1.:1.;
    float s=dot(z-start,right(d))/length(v)*mirror;
    if(abs(s)>.71*factor)return;
    vec2 axis=stem[j].zw-stem[j].xy;
    vec2 px=stem[j].xy+t*axis+ccw(axis)*(s/factor);
    float l=j==1?px.x:px.y;
    float r=j==1?px.y:px.x;
    if(l<float(extent[j].x) || l>=float(extent[j].y))return;
    int a=2*(16*j+min(15,int(l-float(extent[j].x))*16/(extent[j].y-extent[j].x)));
    if(r<float(limits[a]) || r>float(limits[a+1]))return;
    ivec2 q=ivec2(px);
    float opacity=channel(q,1).r;
    if(j>=2 && opacity<.62){
        // Narrow fir needles occasionally fall between neighbouring
        // samples of the 4K scan. Cover the half-texel footprint.
        opacity=max(opacity,.763*max(max(channel(q+ivec2(1,0),1).r,channel(q-ivec2(1,0),1).r),
                                      max(channel(q+ivec2(0,1),1).r,channel(q-ivec2(0,1),1).r)));
    }
    if(opacity<.21)return;
    vec3 surface=channel(q,0).rgb;
    float luma=dot(surface,vec3(.2126,.7152,.0722));
    float exposure=(.885+.326*t)*mix(.82,1.138,light);
    vec3 needle=j<2 ? mix(vec3(.122,.244,.193),vec3(.319,.436,.152),light)
                    : mix(vec3(.061,.244,.192),vec3(.256,.412,.255),light);
    vec3 pigment=needle*clamp(luma/(j<2?.303:.334),.54,1.46);
    float gold=smoothstep(.04,.174,surface.r-surface.g);
    f.rgb=mix(mix(pigment,surface,.154),surface*vec3(1.,.945,.794),gold)*exposure;
    vec2 normal=channel(q,2).xy*2.-1.;
    mat2 local=mat2(normalize(axis)*vec2(1.,-1.),ccw(normalize(axis))*vec2(1.,-1.));
    vec2 line=transpose(local)*normal;
    f.slope=mat2(d,right(d)*mirror)*(line*.892+vec2(.264*(t-.5),s*.249));
    vec2 arm=channel(q,3).rg;
    f.ao=arm.r*(.68+.203*t+.108*light);
    f.wax=.232+.817*(1.-arm.y);
    f.alpha=max(f.alpha,opacity);
}

Finish sprig(vec2 pos,int row){
    int cell=family*4+row;
    Finish f=Finish(vec3(.14,.28,.09),vec2(0.),0.,1.,.2);
    vec2 p=vec2(pos.x-.5,1.-pos.y);
    if(cell<8){
        if(cell==1 || cell==5 || cell==6){
            int count=cell==5?3:4;
            for(int i=0;i<count;i++){
                float a=float(i)*6.283185/float(count)+float(cell)*.782;
                a+=.314*(mixseed(cell*17+i)-.5);
                vec2 d=vec2(sin(a),cos(a));
                float light=.18+.69*mixseed(cell*13+2*i+6);
                shoot(p,vec2(0.,.511)-d*.006,d*(.412+.045*light),
                      (i+cell)%2,.807,light,i%2==1,f);
            }
        }else if(cell==0 || cell==4){
            float flip=cell==0?1.:-1.;
            shoot(p,vec2(.0,.017),vec2(.092*flip,.817),0,1.153,.764,cell==0,f);
        }else{
            float k=float(cell==3);
            float extra=float(cell==2);
            shoot(p,vec2(.012,.073),vec2(.289,.465-.085*extra),0,.621,.27,true,f);
            shoot(p,vec2(-.017,.041),vec2(-.261,.539+.1*k),0,.654,.47,false,f);
            shoot(p,vec2(0.,.023),vec2(.009+.093*k,.727-.118*extra),1,.734,.687+.155*k,false,f);
        }
    }else{
        float k=float(cell-8);
        float shift=.093*(2.*mixseed(cell*61)-1.);
        if(cell==15){
            for(int i=0;i<3;i++){
                float side=float(i-1);
                shoot(p,vec2(.187*side,.026),vec2(side*.067,.866-.141*abs(side)),
                      i==1?2:3,.792,.767-.331*abs(side),i==0,f);
            }
        }else{
            float height=(cell==12?.676:.836+.069*mixseed(13*cell));
            shoot(p,vec2(.0,.015),vec2(shift,height),2+int(k)%4,.893,
                  .237+.623*mixseed(cell*19),int(k)%3==0,f);
            if(cell==9 || cell==11 || cell==13 || cell==14){
                vec2 origin=vec2(.002,.021);
                shoot(p,origin,vec2(-.28,.376),5,.777,.31,false,f);
                shoot(p,origin,vec2(.24,.378),4,.87,.521,true,f);
            }
        }
    }
    return f;
}

void main(){
    ivec2 p=ivec2(gl_GlobalInvocationID.xy);
    vec2 pos=(vec2(p.x,p.y%(h/4))+.5)/vec2(w,h/4);
    // Four coverage samples at the source stage keep thin leaf stems
    // continuous. RGB and relief are filtered with their mask as weight.
    vec3 rgb=vec3(0.);
    vec2 slope=vec2(0.);
    float ao=0.,wax=0.,a=0.;
    for(int s=0;s<4;s++){
        vec2 o=(vec2(float(s%2),float(s/2))-.5)*.5/vec2(w,h/4);
        Finish f=sprig(pos+o,p.y/(h/4));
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
