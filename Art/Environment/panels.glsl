#version 450
// A 12 x 7.5 m pressed and lacquered shell. Build profiles in metres.
// The same die is used for the blue and indigo versions of the tunnel.
layout(local_size_x=8,local_size_y=8) in;
layout(set=0,binding=0,std430) writeonly buffer Sheet { uint pixels[]; };
layout(push_constant,std430) uniform Push { ivec4 region; };
const float mm = .001;
const float texel = 12./4096.;
const float tau = 6.28318530718;

float noise(vec2 p){
	vec3 z=fract(p.xyx*vec3(.11369,.13787,.12437));
	z+=dot(z,z.yzx+19.19);
	return fract((z.x+z.y)*z.z);
}
float roundbox(vec2 p,vec2 span,float radius){
	vec2 q=abs(p)-span+radius;
	return length(max(q,0.))+min(max(q.x,q.y),0.)-radius;
}
float bevel(vec2 p,vec2 span,float cut){
	vec2 q=abs(p)-span;
	return max(max(q.x,q.y),(q.x+q.y+cut)*.70710678);
}
float ins(float d){return 1.-smoothstep(-.00175,.00175,d);}
float fold(float d,float w){return 1.-smoothstep(-w*.5,w*.5,d);}
float stripe(float d,float w){return ins(abs(d)-w);}
float repeat_m(float d,float scale){return mod(d+.5*scale,scale)-scale*.5;}
float hex(vec2 p){p=abs(p);return max(p.y,dot(p,vec2(.8660254,.5)));}
struct Surface { float depth; float cavity; float satin; vec4 layers; };

Surface die(vec2 p){
	vec2 a=abs(p);
	// Rounded cast edge, dark rubber channel and the large central door.
	float outline=bevel(p,vec2(4.65,2.104),.43);
	float door=bevel(p,vec2(4.427,1.936),.356);
	float recess=fold(outline-.038,.17);
	float face=fold(door,.114);
	float lip=fold(abs(outline+.036)-.061,.052);
	float rubber=fold(abs(outline+.146)-.048,.023);
	float inset=fold(abs(door+.071)-.014,.016);
	float high=fold(door+.165,.081);
	float height=-.063*recess+.074*face+.043*lip+.012*rubber-.011*inset+.018*high;
	float ao=1.-.55*recess*(1.-face)-.11*inset;
	float pigment=.36+.14*high+.16*lip-.13*recess*(1.-face);
	float tint=.16+.72*face;
	float alloy=lip*.88+inset*.34;
	float rough=.421-.132*face+.14*rubber;
	float lamp=0.;

	// Separate pressed louvers with visible metal fins. A dark inner grid
	// behind the fins catches almost no direct light.
	vec2 bank=vec2(a.x-2.283,a.y-.966);
	float frame=roundbox(bank,vec2(1.754,.43),.126);
	float shade=fold(frame,.079);
	float wire=fold(abs(frame-.041)-.017,.022);
	height+=wire*.019-.057*shade;
	alloy=max(alloy,wire*.84);
	ao*=1.-.36*shade;
	float dash=repeat_m(bank.x,.237);
	float opening=roundbox(vec2(dash,bank.y),vec2(.076,.29),.048);
	float air=fold(opening,.026)*shade;
	float recess_rim=fold(abs(opening-.018)-.016,.016)*shade;
	float tooth=fold(dash+.017,.083);
	float screen=stripe(repeat_m(bank.y,.049),.007)*stripe(repeat_m(dash,.036),.007);
	height+=.017*recess_rim+air*(.034*tooth-.039);
	ao*=1.-air*(.84-.38*tooth);
	pigment=mix(pigment,.166+.046*screen+.18*tooth,air);
	alloy=max(alloy,.752*recess_rim);
	tint*=1.-.72*shade;
	rough+=.147*air;

	// An anodised service strip, inset enamel lights, retaining clips
	// and a switch with a painted index. All steps have physical depth.
	float rib=roundbox(p,vec2(3.88,.238),.196);
	float spine=fold(rib,.081);
	float pad=fold(roundbox(p,vec2(3.713,.098),.094),.025);
	height+=spine*.041-.019*pad;
	pigment+=.14*spine-.216*pad;
	alloy=mix(alloy,.88,spine-pad);
	ao*=1.-.25*pad;
	float diodes=ins(roundbox(vec2(repeat_m(p.x,.162),p.y),vec2(.055,.042),.012));
	lamp+=diodes*pad*stripe(a.x-2.969,.473);
	float clip=bevel(vec2(a.x-3.85,p.y),vec2(.238,.355),.098);
	float clasp=fold(clip,.056);
	height+=.083*clasp+.012*fold(abs(clip+.067)-.024,.018);
	alloy=mix(alloy,.874,clasp);
	rough=mix(rough,.293,clasp);
	vec2 latch=vec2(p.x,a.y-.86);
	float sleeve=roundbox(latch,vec2(.247,.685),.137);
	float notch=fold(sleeve,.068);
	float insert=fold(roundbox(latch,vec2(.122,.506),.074),.036);
	float grip=fold(roundbox(latch,vec2(.08,.27),.066),.024);
	height+=.034*notch-.054*insert+.079*grip;
	ao*=1.-.51*(insert-grip);
	alloy=max(alloy,notch-insert+.88*grip);
	pigment+=.092*grip+.039*notch;
	float screws=length(a-vec2(4.111,1.527));
	vec2 bolt=a-vec2(4.111,1.527);
	if(a.x<3.73){bolt=vec2(a.x-.382,a.y-1.618);screws=length(bolt);}
	float washer=fold(screws-.105,.028);
	float nut=fold(hex(bolt)-.072,.016);
	float socket=fold(hex(bolt)-.033,.013);
	pigment=mix(pigment,.467+.14*nut-.53*socket,washer);
	tint*=1.-washer;
	alloy=max(alloy,washer-.79*socket);
	ao*=1.-.742*socket-.27*stripe(screws-.114,.018);
	rough=mix(rough,.214+.23*socket,washer);
	height+=.016*washer+.036*nut-.024*socket-.007*fold(abs(screws-.116)-.018,.021);

	// Subtle rolled seams on the rest of the wall and a registration mark.
	float web=bevel(p,vec2(5.47,2.94),.66);
	float kerf=fold(abs(web)-.057,.042);
	float edge=fold(abs(web+.129)-.016,.016);
	height+=.013*edge-.031*kerf;
	ao*=1.-.45*kerf;
	alloy=max(alloy,edge*.49);
	float marker=stripe(a.y-2.462,.107)*stripe(a.x-2.87,.612);
	float hashmarks=stripe(repeat_m(a.x-a.y*.621,.184),.048);
	pigment=mix(pigment,.764,marker*hashmarks);
	lamp+=.52*marker*hashmarks;
	return Surface(height,ao,clamp(rough,.12,.87),vec4(pigment,tint,alloy,lamp));
}

void main(){
	ivec2 pixel=ivec2(gl_GlobalInvocationID.xy);
	vec2 at=vec2(pixel+ivec2(0,region.z))+.5;
	vec2 p=(at-vec2(region.xy)*.5)*texel;
	Surface m=die(p);
	vec2 ex=vec2(texel,0.);
	vec2 delta=vec2(die(p+ex).depth-die(p-ex).depth,die(p+ex.yx).depth-die(p-ex.yx).depth);
	vec2 profile=normalize(vec3(-delta.y,delta.x,2.*texel)).xy;
	// Very fine drawn grain and shallow dings. No photographic grime.
	float brush=(noise(floor(at*vec2(.031,.88)))-.5)*.8+(noise(at)-.5)*.2;
	float dust=noise(floor(at*vec2(.615,1.)))-.5;
	m.layers.x+=.014*brush+.01*dust;
	m.satin+=.047*brush+.026*dust;
	vec4 relief=vec4(.5+.5*profile,m.cavity,m.satin);
	int index=pixel.x+pixel.y*region.x;
	pixels[index]=packUnorm4x8(m.layers);
	pixels[index+region.w*region.x]=packUnorm4x8(relief);
}
