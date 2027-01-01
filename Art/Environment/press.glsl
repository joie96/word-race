#version 450
// A 12 m press, mirrored down the centre of the raceway. Work
// in metres, with positive X from the centre to the shoulder.
// RGBA = linear enamel + metal, RGBA = slope, contact and roughness.
layout(local_size_x=8,local_size_y=8) in;
layout(set=0,binding=0,std430) writeonly buffer Sheet { uint pixels[]; };
layout(push_constant,std430) uniform Push { ivec4 region; };
const float texel = 12./4096.;
const float tau = 6.28318530718;

float hash(vec2 p){
	vec3 z=fract(p.xyx*vec3(.11369,.13787,.12437));
	z+=dot(z,z.yzx+19.19);
	return fract((z.x+z.y)*z.z);
}
float noise(vec2 p,vec2 span){
	p=p*span/12.;
	vec2 id=floor(p);
	vec2 part=fract(p);
	part*=part*(3.-2.*part);
	return mix(
		mix(hash(mod(id,span)),hash(mod(id+vec2(1.,0.),span)),part.x),
		mix(hash(mod(id+vec2(0.,1.),span)),hash(mod(id+1.,span)),part.x),
		part.y);
}
float line(float d,float limit){
	return 1.-smoothstep(limit-texel,limit+texel,abs(d));
}
float box(vec2 p,vec2 size,float r){
	vec2 q=abs(p)-size+r;
	return length(max(q,0.))+min(max(q.x,q.y),0.)-r;
}
float around(float d,float span){ return mod(d+.5*span,span)-.5*span; }
float hex(vec2 p){p=abs(p);return max(p.y,dot(p,vec2(.8660254,.5)));}
struct Stamp {float z; float cavity; float satin; vec3 color; float metal;};

#include "die.glsl"

void main(){
	ivec2 pixel=ivec2(gl_GlobalInvocationID.xy);
	vec2 at=vec2(pixel+ivec2(0,region.z))+.5;
	vec2 p=at*texel;
	Stamp stamp=press(p);
	vec2 ex=vec2(texel,0.);
	vec2 grad=vec2(press(p-ex).z-press(p+ex).z,press(p-ex.yx).z-press(p+ex.yx).z);
	vec2 profile=normalize(vec3(grad,2.*texel)).xy;
	// Very shallow directional scratches follow the press roller. Both
	// ends meet at exactly 12 m. Keep chips local to edges and fasteners.
	float broad=noise(p,vec2(8.,4.));
	float bleed=noise(p,vec2(31.,11.));
	float spots=noise(p,vec2(153.,121.));
	float coat=noise(p,vec2(325.,51.));
	float slash=noise(p+vec2(.6*p.y+.022*bleed,0.),vec2(1340.,26.));
	float pin=noise(p,vec2(1102.,987.));
	float chip=smoothstep(.57,.84,pin)*smoothstep(.51,.81,spots);
	float damage=chip*(.23+1.53*max(0.,1.-stamp.cavity));
	float lines=smoothstep(.77,.892,slash)*smoothstep(.33,.86,coat);
	float rub=smoothstep(.46,.79,bleed)*(.36+.51*coat);
	float warmth=broad*.57+bleed*.43-.5;
	float flake=hash(at)-.5;
	vec3 enamel=stamp.color;
	enamel*=.89+.14*broad+.076*spots+.05*(coat-.5)+.058*flake;
	enamel*=1.-.56*damage+.177*lines-.096*rub;
	enamel+=vec3(.024,.012,-.017)*warmth;
	float gloss=clamp(stamp.satin+.071*(pin-.5)+.083*(coat-.5)+.09*warmth-.061*rub+.13*damage-.04*lines,.14,.93);
	profile+=.008*vec2(flake,hash(at+81.)-.5)+.008*(pin-.5);
	vec4 bump=vec4(.5+.5*profile,stamp.cavity*(1.-damage*.28),gloss);
	int index=pixel.x+pixel.y*region.x;
	pixels[index]=packUnorm4x8(vec4(enamel,stamp.metal));
	pixels[index+region.w*region.x]=packUnorm4x8(bump);
}
