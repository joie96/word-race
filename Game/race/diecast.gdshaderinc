// Track-space IBL. The channels encode log(1 + 6 * L) independently.
// Use explicit LOD to keep highlights stable on metal trim in the distance.
uniform sampler2DArray sky_samples : filter_linear_mipmap,repeat_disable;
uniform vec3 light_pair = vec3(-1.,0.,0.);
uniform vec3 offset_a = vec3(0.);
uniform vec3 offset_b = vec3(0.);

vec2 octahedron(vec3 d) {
	vec2 f=d.xz/max(.001,dot(abs(d),vec3(1.)));
	if (d.y<0.) f=(1.-abs(f.yx))*mix(vec2(-1.),vec2(1.),step(vec2(0.),f));
	return f*.5+.5;
}

vec3 illumination(vec2 ua,vec2 ub,float lod) {
	vec3 a=textureLod(sky_samples,vec3(ua,light_pair.x),lod).rgb;
	vec3 b=textureLod(sky_samples,vec3(ub,light_pair.y),lod).rgb;
	return (mix(exp(3.59155*a),exp(3.59155*b),light_pair.z)-1.)/6.;
}

vec3 energy(vec3 ray) {
	// Diffuse irradiance has its own cosine weighted level.
	vec2 uv=octahedron(ray);
	return illumination(uv,uv,6.);
}

vec2 parallax(vec3 d,vec3 offset,float radius) {
	// A smooth cage around the car keeps the reflected surroundings
	// continuous even when riding high above the road on a vertical wall.
	vec3 o=offset*inversesqrt(radius*radius+3.1*dot(offset,offset));
	float a=dot(d,o);
	return octahedron(o+d*(sqrt(max(.0,1.+a*a-dot(o,o)))-a));
}

vec3 reflection(vec3 ray,float roughness,float distance_m) {
	float level=clamp(roughness*8.15-.31+.92*smoothstep(8.,45.,distance_m),.13,4.96);
	// Oblique rays catch the rail and nearby buildings. Steeper rays
	// see more of the far sky, with a much smaller parallax shift.
	float room=36.+62.*ray.y*ray.y;
	vec2 a=parallax(ray,offset_a,room);
	vec2 b=parallax(ray,offset_b,room);
	return illumination(a,b,level);
}
