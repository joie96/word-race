// The same two triangles and diagonal as Landscape.ground_at, on both LODs.
uniform sampler2D bathymetry : filter_nearest,repeat_disable;
uniform vec2 terrain_origin;
uniform float interval;
uniform int pitch;

float bottom(vec2 p) {
	vec2 step_uv=(p-terrain_origin)/(interval*float(pitch));
	ivec2 cell=ivec2(floor(step_uv))*pitch;
	vec2 f=fract(step_uv);
	float a=texelFetch(bathymetry,cell,0).r;
	float b=texelFetch(bathymetry,cell+ivec2(pitch,0),0).r;
	float c=texelFetch(bathymetry,cell+ivec2(0,pitch),0).r;
	float d=texelFetch(bathymetry,cell+ivec2(pitch,pitch),0).r;
	return a+(b-a)*f.x+(c-a)*f.y+max(0.,f.x+f.y-1.)*(d+a-b-c);
}
