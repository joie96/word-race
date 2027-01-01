#version 450
// A gallery of charged cumulus. All lengths are in local metres. The cloud
// shape, solar attenuation and sky fill are evaluated before packaging.
// Marching it in a race no longer needs iterative noise or lighting.
layout(local_size_x=8,local_size_y=8,local_size_z=4) in;
layout(set=0,binding=0,std430) restrict buffer First {uint voxels[];};
layout(set=0,binding=1,std430) restrict buffer Second {uint result[];};
layout(push_constant,std430) uniform Parameters {
	vec4 resolution;
	vec4 extent;  // course-aligned half dimensions and seed
	vec4 gallery; // radii at each end, half length and mode
	vec4 sun;
} pars;
ivec3 shape=ivec3(pars.resolution.xyz);
vec3 half_box=pars.extent.xyz;
int at(ivec3 cell,ivec3 size){
	return (cell.z*size.y+cell.y)*size.x+cell.x;
}
vec4 hash4(uvec4 v) {
	v ^= v >> 16u;
	v *= 0x7feb352du;
	v ^= v >> 15u;
	v *= 0x846ca68bu;
	v ^= v >> 16u;
	return vec4(v)*(1.0/4294967296.0);
}
float noise3(vec3 p){
	ivec3 i=ivec3(floor(p));
	vec3 u=fract(p);
	u=u*u*(3.0-2.0*u);
	uint k=uint(i.x)+uint(i.y)*349u+uint(i.z)*1379u;
	uvec4 q=uvec4(k)+uvec4(0u,1u,349u,350u);
	vec4 s=mix(hash4(q),hash4(q+1379u),u.z);
	vec2 t=mix(s.xz,s.yw,u.x);
	return mix(t.x,t.y,u.y)-.5;
}
float cells(vec3 p){
	ivec3 base=ivec3(floor(p));
	vec3 f=fract(p);
	float best=4.;
	for(int k=-1;k<=1;k++)for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
		ivec3 offset=ivec3(i,j,k);
		ivec3 c=base+offset;
		uint key=uint(c.x)+uint(c.y)*373u+uint(c.z)*1793u;
		vec3 d=vec3(offset)+.112+.776*hash4(key+uvec4(5u,37u,1754u,0u)).xyz-f;
		best=min(best,dot(d,d));
	}
	return .514-sqrt(best);
}
const mat3 twist=mat3(.00,.8,.60,-.8,.36,-.48,-.6,-.48,.64);

vec4 buildup(vec3 p){
	float along=pars.gallery.z;
	float skirt=along-abs(p.z);
	float rim=mix(pars.gallery.x,pars.gallery.y,clamp(.5+.5*p.z/along,0.,1.));
	float altitude=length(p.xy)-rim;
	if(altitude < -6.5 || altitude>38.0) return vec4(0.);
	vec3 drift=p*.049+vec3(pars.extent.w,83.,23.);
	float spin=sin(.022*p.z+pars.extent.w)+.6*noise3(drift*.39);
	drift.xy+=spin*.29*vec2(-drift.y+83.,drift.x-pars.extent.w);
	vec3 q=drift+vec3(.25*noise3(drift*1.72),.22*noise3(twist*drift*1.81),.176*noise3(drift*1.73+7.13));
	float broad=noise3(q*.47);
	float pad=cells(q*.83);
	float tuft=cells(twist*q*1.88);
	float erosion=.51*noise3(q*3.93)+.24*noise3(twist*q*7.84)+.146*noise3(q*12.7);
	float lobe=pad*1.17+.64*broad+.61*tuft+.53*erosion;
	float depth=altitude+10.41*lobe-3.62;
	float ins=smoothstep(-5.71,5.08,depth)*smoothstep(-6.47,-2.61,altitude);
	float outs=1.-smoothstep(20.,36.,altitude-lobe*15.);
	float mouth=smoothstep(-15.4,11.7,skirt+13.63*broad+16.47*lobe);
	float body=ins*outs*mouth*(.76+1.39*lobe+.23*erosion);
	body=clamp(body,0.,1.25)*(1.-smoothstep(30.,37.,altitude))*smoothstep(-18.5,-11.,skirt);
	return vec4(body*.8,.5+.74*lobe,.5+.89*erosion,1.-smoothstep(-11.,31.,skirt));
}
float sample_at(ivec3 q) {
	if(any(lessThan(q,ivec3(0)))||any(greaterThanEqual(q,shape)))return .0;
	return float(voxels[at(q,shape)]&255u)*(1./255.);
}
float f(vec3 p) {
	ivec3 i=ivec3(floor(p));
	vec3 u=fract(p);
	vec4 bottom=vec4(sample_at(i),sample_at(i+ivec3(1,0,0)),sample_at(i+ivec3(0,1,0)),sample_at(i+ivec3(1,1,0)));
	vec4 top=vec4(sample_at(i+ivec3(0,0,1)),sample_at(i+ivec3(1,0,1)),sample_at(i+ivec3(0,1,1)),sample_at(i+ivec3(1,1,1)));
	vec4 s=mix(bottom,top,u.z);
	vec2 h=mix(s.xz,s.yw,u.x);
	return mix(h.x,h.y,u.y);
}
float exposure(vec3 start,vec3 direction,float limit){
	vec3 delta=direction*vec3(shape)/(2.*half_box);
	float tau=0.;
	float last=0.;
	for(int i=1;i<=13;i++){
		float u=float(i)/13.;
		float t=limit*u*(.29+.71*u);
		tau+=f(start+delta*(.5*(last+t)))*(t-last);
		last=t;
	}
	return tau;
}
vec4 scatter(ivec3 coord,vec3 p){
	vec4 grain=unpackUnorm4x8(voxels[at(coord,shape)]);
	if(grain.x<=.0)return vec4(.0);
	vec3 pos=vec3(coord);
	vec3 sun=pars.sun.xyz;
	float sky=exposure(pos,vec3(0,1,0),25.);
	float direct=exposure(pos,sun,58.);
	float reflected=exposure(pos,vec3(-sun.x,sun.y,-sun.z),17.);
	float facing=exposure(pos,normalize(vec3(-p.xy,.0001)),12.);
	float diffuse=mix(.071,1.,exp(-.129*sky-.075*reflected));
	float daylight=.69*exp(-.21*direct)+.31*exp(-.043*direct);
	float edge=exp(-.22*facing);
	float occlusion=clamp(.79*diffuse+.64*daylight+.153*edge,0.,1.);
	float scatter=.037+.491*diffuse+.37*daylight+.153*edge;
	scatter+=.142*grain.w+.25*(grain.z-.5)+.182*(.5-grain.y);
	return vec4(grain.x,scatter,occlusion,daylight);
}
void main() {
	ivec3 cell=ivec3(gl_GlobalInvocationID.xyz);
	int pass_no=int(pars.gallery.w);
	if(any(greaterThanEqual(cell,shape))) return;
	int address=at(cell,shape);
	vec3 p=((vec3(cell)+.5)/vec3(shape)*2.-1.)*half_box;
	if(pass_no==0){
		voxels[address]=packUnorm4x8(buildup(p));
	} else if(pass_no==1){
		result[address]=packUnorm4x8(scatter(cell,p));
	} else {
		// Filter pre-multiplied lighting to avoid black rims on lower levels.
		vec4 sum=vec4(.0);
		for(int j=0;j<8;j++){
			ivec3 source=2*cell+ivec3(j&1,(j>>1)&1,(j>>2)&1);
			vec4 v=unpackUnorm4x8(voxels[at(source,shape*2)]);
			sum+=vec4(v.r,v.gba*v.r);
		}
		result[address]=packUnorm4x8(vec4(sum.x*.125,sum.yzw/max(1e-6,sum.x)));
	}
}
