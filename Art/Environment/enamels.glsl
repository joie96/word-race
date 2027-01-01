#version 450
// A 1.28 m lacquer sample and a 48 cm carbon twill. Values are linear.
// Repeated droplets and yarns wrap on whole cell boundaries. Mip filtering
// converges to the same neutral angle and finish for every vehicle.
layout(local_size_x=8,local_size_y=8) in;
layout(set=0,binding=0,std430) writeonly buffer Sheet { uint pixels[]; };
layout(push_constant,std430) uniform Push { ivec4 region; };
const float tau = 6.28318530718;

vec3 sample_cell(vec2 id){
	vec3 z=fract(id.xyx*vec3(.11369,.13787,.12437));
	z+=dot(z,z.yzx+19.19);
	return fract((z.xxy+z.yzz)*z.zyx);
}
float noise(vec2 p,float n){
	vec2 id=floor(p*n);
	vec2 part=fract(p*n);
	part*=part*(3.-2.*part);
	return mix(
		mix(sample_cell(mod(id,n)).x,sample_cell(mod(id+vec2(1.,.0),n)).x,part.x),
		mix(sample_cell(mod(id+vec2(.0,1.),n)).x,sample_cell(mod(id+1.,n)).x,part.x),
		part.y);
}
// Centred specular flakes in two sizes with a random slant. Slightly
// oblong platelets have a bright face and a fine dark trailing edge.
vec3 flake(vec2 uv, float count){
	vec2 st=uv*count;
	vec3 key=sample_cell(mod(floor(st),count));
	vec2 local=fract(st)-.5-(key.xy-.5)*.57;
	float a=tau*key.z;
	vec2 axis=vec2(cos(a),sin(a));
	vec2 coord=vec2(dot(local,axis),dot(local,axis.yx*vec2(1.,-1.)));
	float k=length(coord*vec2(.71,1.31));
	float width=.051+.123*key.y;
	float cov=1.-smoothstep(width-.066,width+.011,k);
	return vec3(axis*(.77+.22*key.z),.14+.86*key.z)*cov;
}
vec4 pearl(vec2 p){
	vec3 large=flake(p,142.);
	vec3 small=flake(p+vec2(.061,.154),286.);
	float drum=noise(p,64.);
	float clear=noise(p,187.);
	float scatter=noise(p,673.);
	float granular=sample_cell(floor(p*2048.)).x;
	vec2 peel=vec2(drum,clear)-.5;
	vec2 axis=.35*large.xy+.23*small.xy;
	vec2 normal=.5+axis+peel*.24+vec2(scatter-.5)*.056;
	float seed=.5+.36*(granular-.5)+.22*(scatter-.5)+.18*(drum-.5);
	float scatter_mask=.044+large.z*.763+small.z*.51+.026*scatter;
	return vec4(normal,seed,scatter_mask);
}
// The 2/2 weave runs two ribbons over, two under, offset by one at
// each crossover. Resolve the individual filaments into the coarse mips.
vec4 carbon(vec2 uv){
	vec2 st=uv*48.;
	vec2 n=floor(st);
	vec2 p=fract(st);
	bool s=mod(n.x+n.y,4.)<2.;
	float along=mod((s?n.x:n.y)+(s?n.y:n.x)+(s?p.y:p.x),2.)-.96;
	float thread=s?p.x:p.y;
	float crosswise=thread-.5;
	float arch=cos(crosswise*3.14159265);
	float wave=cos(1.570796*along);
	float fleck=noise(uv,422.);
	float filament=sin(thread*7.*tau+.28*noise(uv,61.));
	float edge=smoothstep(.463,.508,abs(crosswise));
	float light=.27+.24*wave+.19*arch+.07*filament+.034*(fleck-.5);
	vec2 slope=vec2(.117*crosswise+.013*filament,.083*along);
	float sheet=light*(1.-edge*.62);
	return vec4(.5+(s?slope:slope.yx),sheet,s?.91:.09);
}
void main(){
	ivec2 pixel=ivec2(gl_GlobalInvocationID.xy);
	vec2 uv=(vec2(pixel+ivec2(0,region.z))+.5)/vec2(region.xy);
	vec2 quarter=.25/vec2(region.xy);
	vec4 lacquer=vec4(0.), laminate=vec4(0.);
	for(int a=-1;a<=1;a+=2)for(int b=-1;b<=1;b+=2){
		vec2 sub=uv+quarter*vec2(a,b);
		lacquer+=pearl(sub);
		laminate+=carbon(sub);
	}
	int i=pixel.x+pixel.y*region.x;
	pixels[i]=packUnorm4x8(lacquer*.25);
	pixels[i+region.w*region.x]=packUnorm4x8(laminate*.25);
}
