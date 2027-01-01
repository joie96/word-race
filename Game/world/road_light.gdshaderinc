// Local outgoing light for the road. Each rendered chunk knows its
// progress interval. Rows in the lookup describe paths, so a bridge
// above another road never borrows the lower road's surroundings.
instance uniform vec4 photo_line = vec4(0.);
uniform bool surveyed = false;
uniform sampler2DArray track_photos : filter_linear_mipmap,repeat_disable;
uniform sampler2D photo_positions : filter_nearest,repeat_disable;

vec3 incoming(vec4 eye,vec3 p,vec3 d,float distance_m,float lod) {
	// Reproject to a local sphere. Working from each eye separately keeps
	// the canyon rim in place when the reflected ray crosses a junction.
	vec3 o=p-eye.xyz;
	o*=min(1.,.72*distance_m/max(.01,length(o)));
	float a=dot(d,o);
	vec3 ray=o+d*(sqrt(max(.0,a*a+distance_m*distance_m-dot(o,o)))-a);
	vec2 f=ray.xz/max(.001,dot(abs(ray),vec3(1.)));
	if(ray.y<0.)f=(1.-abs(f.yx))*mix(vec2(-1.),vec2(1.),step(vec2(0.),f));
	return textureLod(track_photos,vec3(f*.5+.5,eye.w),lod).rgb;
}

vec3 around(vec3 p,float y,vec3 d,float distance_m,float lod) {
	float progress=clamp((y-photo_line.y)*photo_line.z,0.,photo_line.w);
	int i=min(int(photo_line.w)-1,int(floor(progress)));
	int branch=int(photo_line.x);
	vec4 a=texelFetch(photo_positions,ivec2(i,branch),0);
	vec4 b=texelFetch(photo_positions,ivec2(i+1,branch),0);
	float u=progress-float(i);
	// Decode first. Interpolating log intensity would dim a reflection
	// at the midpoint between two probes on opposite sides of a shadow.
	vec3 left=exp(3.59155*incoming(a,p,d,distance_m,lod));
	vec3 right=exp(3.59155*incoming(b,p,d,distance_m,lod));
	return (mix(left,right,u)-1.)/6.;
}
