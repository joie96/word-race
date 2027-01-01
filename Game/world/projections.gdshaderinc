// The lighting normal can curve away from the face at root flares.
// Fade the projection parallel to the actual triangle to avoid streaks.
vec3 projection_weights(vec3 p, vec3 n){
	vec3 area=cross(dFdx(p),dFdy(p));
	vec3 plane=abs(area)*inversesqrt(max(1.e-24,dot(area,area)));
	vec3 w=abs(n)*smoothstep(vec3(.047),vec3(.4),plane)+.062*plane;
	w*=w;
	w*=w;
	return w/max(dot(w,vec3(1.)),.00001);
}

vec3 stone_sample(sampler2D source, vec3 position, vec3 w){
	return texture(source,position.zy).rgb*w.x
	     + texture(source,position.xz).rgb*w.y
	     + texture(source,position.xy).rgb*w.z;
}

vec3 rock_normal(sampler2D source,vec3 p,vec3 w,vec3 n){
	vec2 e=(texture(source,p.zy).rg*vec2(2.,-2.)+vec2(-1.,1.))*w.x;
	vec2 t=(texture(source,p.xz).rg*vec2(2.,-2.)+vec2(-1.,1.))*w.y;
	vec2 f=(texture(source,p.xy).rg*vec2(2.,-2.)+vec2(-1.,1.))*w.z;
	vec3 g=vec3(t.x+f.x,-e.y-f.y,t.y+e.x);
	return g-n*dot(n,g);
}
