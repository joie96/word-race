// The tangent bitangent pair follows an independent UV2 chart. This
// also works on mirrored blades and nonuniformly scaled instances.
vec3 growth_gradient(vec3 p,vec3 n,vec2 chart,vec2 strength){
	vec3 dx=dFdx(p),dy=dFdy(p);
	vec2 u=dFdx(chart),v=dFdy(chart);
	vec3 x=cross(dy,n),y=cross(n,dx);
	vec3 s=x*u.x+y*v.x;
	vec3 t=x*u.y+y*v.y;
	float dir=sign(dot(x,dx));
	return dir*(s*strength.x*inversesqrt(max(1.0e-16,dot(s,s)))+
				t*strength.y*inversesqrt(max(1.0e-16,dot(t,t))));
}

// The upper-left petal of the 8K Poly Haven Gazania. The studio
// retains a 1536 by 512 window with 1:1 coverage of every vein.
vec2 blossom_chart(float s,float t) {
	float w=14.+98.*pow(max(.0,sin(PI*pow(t,1.58))),.69);
	return vec2(1360.-1120.*t,214.+93.*smoothstep(.35,1.,t)+s*w)/vec2(1536.,512.);
}

vec2 anthurium_chart(float s,float t) {
	float w=10.+117.*sin(PI*pow(t,1.42));
	return vec2(1225.-1123.*t,1156.+145.*t-3.*sin(PI*t)+s*w)/2048.;
}
