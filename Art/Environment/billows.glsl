#version 450
// Offline cloud painting, upper hemisphere. Store opacity, sky fill and
// directional light separately. Runtime palettes tint the shapes for each race.
// Azimuth zero points towards the sun. A single volume wraps over the seam.
layout(local_size_x=8,local_size_y=8) in;
layout(set=0,binding=0,std430) restrict writeonly buffer ImageData {uint pixels[];};
layout(push_constant,std430) uniform Parameters {
	vec4 grid;     // dimensions, row offset, subpixels
	vec4 style;    // seed, solar elevation, threshold, cloud height
	vec4 erosion;  // edge breakdown, base, scale, drift
} pars;
const float PI=3.14159265359;
float saturate(float x){return clamp(x,0.,1.);}
vec4 hash4(uvec4 v) {
	v ^= v >> 16u;
	v *= 0x7feb352du;
	v ^= v >> 15u;
	v *= 0x846ca68bu;
	v ^= v >> 16u;
	return vec4(v)*(1.0/4294967296.0);
}
float value_noise(vec3 p){
	ivec3 cell=ivec3(floor(p));
	vec3 u=p-vec3(cell);
	u=u*u*(3.-2.*u);
	uint base=uint(cell.x)+uint(cell.y)*269u+uint(cell.z)*23771u;
	uvec4 corner=uvec4(0u,1u,269u,270u)+base;
	vec4 t=mix(hash4(corner),hash4(corner+23771u),u.z);
	vec2 b=mix(t.xy,t.zw,u.y);
	return mix(b.x,b.y,u.x);
}
const mat3 twist=mat3(.00,.8,.60,-.80,.36,-.48,-.60,-.48,.64);
float field(vec3 p, bool fine){
	// A solid core and distinctly smaller cauliflower lobes. The cloud
	// top expands into the wind while its flat base stays at one altitude.
	float base=pars.erosion.y;
	float shift=pars.style.x;
	vec2 s=p.xz*pars.erosion.z+vec2(shift*1.27,-shift*1.634);
	float ground=base-.00191*dot(p.xz,p.xz);
	float h=(p.y-ground)/pars.style.w;
	if(h<-.1 || h>1.17)return 0.;
	vec3 q=vec3(s.x+pars.erosion.w*h,h*2.7,s.y);
	float bank=value_noise(vec3(s*.163,shift))-.5;
	float dome=value_noise(twist*(q*.426)+shift);
	float swell=value_noise(q*1.21+vec3(0.,2.,.38));
	float lobes=1.-abs(2.*value_noise(twist*q*2.19+3.99)-1.);
	float central=.337+.35*bank+.176*(dome-.5);
	float border=abs(h-central)*.76;
	float core=.63*dome+.37*swell+.69*bank+.062*(lobes-.5)-border;
	if(core<pars.style.z-.31)return 0.;
	vec3 torn=q;
	float puff=value_noise(twist*torn*4.38+1.31)-.5;
	float grit=value_noise(torn*9.3-.43)-.5;
	float small=value_noise(twist*torn*18.77)-.5;
	float chip=fine?value_noise(torn*41.11+8.11)-.5:0.;
	float fringe=.157*puff+.074*grit+.035*small+.018*chip;
	core+=pars.erosion.x*fringe;
	float fade=smoothstep(-.036,.096,h+.17*fringe);
	return smoothstep(-.047,.182,core-pars.style.z)*fade*(1.-smoothstep(.77,1.17,h));
}

vec3 cloud(vec3 dir,float jitter){
	if(dir.y<.0004)return vec3(0.);
	vec3 sun=vec3(sqrt(1.-pars.style.y*pars.style.y),pars.style.y,0.);
	float base=pars.erosion.y;
	float span=pars.style.w;
	float dist=(base-.09*span)/max(.001,dir.y+.067);
	float far_t=min(52.,(base+span*1.2)/max(.006,dir.y));
	float step_size=(far_t-dist)*.00712;
	dist+=step_size*jitter;
	float transmittance=1.;
	float bounced=0.;
	float direct=0.;
	for(int j=0;j<164;j++){
		if(dist>far_t || transmittance<.005)break;
		vec3 sample_p=dir*dist;
		float rho=field(sample_p,true);
		if(rho>.001){
			float ao=field(sample_p+vec3(0.,.39,0.),false);
			float optical=.27*field(sample_p+.15*sun,false);
			optical+=.49*field(sample_p+.47*sun,false);
			optical+=.81*field(sample_p+1.09*sun,false);
			optical+=1.02*field(sample_p+2.01*sun,false);
			optical+=1.38*field(sample_p+3.46*sun,false);
			float scatter=.73*exp(-optical*3.35)+.27*exp(-optical*.72);
			float ambient=clamp(.27+.66*(1.-ao)+.22*((sample_p.y-base)/span),0.,1.);
			float mass=1.-exp(-rho*step_size*4.36);
			float k=transmittance*mass;
			bounced+=k*ambient;
			direct+=k*scatter;
			transmittance*=1.-mass;
		}
		dist+=step_size*(rho<.001?1.39:1.);
	}
	return vec3(1.-transmittance, bounced, direct);
}

void main(){
	ivec2 ix=ivec2(gl_GlobalInvocationID.xy);
	vec2 pixel=vec2(ix)+vec2(0.,pars.grid.z);
	vec4 random=hash4(uvec4(1u,7u,161u,279u)+uint(pixel.x)+uint(pixel.y)*14321u);
	vec3 result=vec3(0.);
	int ss=int(pars.grid.w);
	for(int j=0;j<ss;j++){
		vec2 sub=ss==1?vec2(.5):vec2(.25+.5*float(j%2),.25+.5*float(j/2));
		vec2 uv=(pixel+sub)/pars.grid.xy;
		float a=(uv.x-.5)*2.*PI;
		float h=uv.y*PI*.5;
		vec3 direction=vec3(cos(a)*cos(h),sin(h),sin(a)*cos(h));
		result+=cloud(direction,random[j]);
	}
	pixels[ix.x+int(pars.grid.x)*ix.y]=packUnorm4x8(vec4(result/float(ss),1.));
}
