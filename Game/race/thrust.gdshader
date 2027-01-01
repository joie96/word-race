shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
uniform float time = 0.;
uniform float power = 1.;
uniform bool core = false;
varying float angle;
varying float t;
void vertex(){
	angle = UV.x * 6.283185307;
	t = 1.-UV.y;
	float rip = sin(t*26.-time*32.+angle*3.)*.076+cos(t*14.+angle*2.-time*21.)*.091;
	VERTEX.xz *= 1.+rip+.17*sin(t*24.-time*6.);
	VERTEX.z += t*t*.042*sin(time*27.+t*9.);
	VERTEX.x += t*t*.052*cos(time*33.+t*7.);
}
void fragment() {
	float v = clamp(t,.0,1.);
	float flame = sin(angle*6.+t*28.-time*24.)*.104+.09*sin(angle*11.-time*54.);
	float cone = clamp(1.-v+.33*flame,0.,1.);
	float shock = .5+.5*cos(30.*v+sin(time*7.)*.6);
	float pulse = (1.+flame+shock*.44)*power;
	ALBEDO = (core ? mix(vec3(2.7,5.7,7.),vec3(.1,.719,2.9),v) :
		mix(vec3(.026,.65,2.9),vec3(.39,.019,1.64),v))*pulse;
	ALPHA = cone*(core?.94:.59);
}
