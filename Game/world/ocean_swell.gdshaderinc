// The same low-frequency wave drives the sea surface and moored objects.
// X,Y give the world-space X,Z corner. Z is the grid spacing in metres.
uniform vec3 sea_grid = vec3(0.,0.,1.);

float ocean_height(vec2 chart,float clock){
	float slow=sin(dot(chart,vec2(.019,.028))+clock*.13);
	float broad=cos(dot(chart,vec2(.005,-.014))-clock*.29);
	float relief=sin(dot(chart,vec2(.051,.028))+clock*.71+2.6*broad+.9*slow);
	relief+=.57*cos(dot(chart,vec2(.061,-.053))-clock*.43+slow*3.2);
	return .77*(relief*.623+slow*.32)*(1.-.29*abs(broad));
}

// PlaneMesh interpolates two triangles per cell. Sample those vertices,
// not the continuous wave, to keep small hulls on the coarser far grid too.
// Return the normal of that triangle and its height at the anchor.
vec4 mooring(vec2 p,float clock){
	float step_m=sea_grid.z;
	vec2 grid=(p-sea_grid.xy)/step_m;
	vec2 uv=fract(grid);
	vec2 first=sea_grid.xy+floor(grid)*step_m;
	float flip=uv.x+uv.y>1. ? -1. : 1.;
	if(flip<0.){
		first+=vec2(step_m);
		uv=vec2(1.)-uv;
	}
	float h=ocean_height(first,clock);
	vec2 delta=vec2(ocean_height(first+vec2(flip*step_m,0.),clock),
					ocean_height(first+vec2(0.,flip*step_m),clock))-h;
	vec2 slope=-flip*delta/step_m;
	return vec4(normalize(vec3(slope.x,1.,slope.y)),h+dot(uv,delta));
}

mat3 float_pose(mat3 basis,vec3 up){
	// Boats and buoys are anchored upright with uniform scale and any yaw.
	vec3 top=normalize(transpose(basis)*up);
	vec3 nose=normalize(cross(vec3(1.,0.,0.),top));
	return mat3(cross(top,nose),top,nose);
}
