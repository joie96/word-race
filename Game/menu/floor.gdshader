shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	vec2 p=(UV-.5)*24.;
	float r=length(p);
	float ring=exp(-abs(r-3.72)*4.4);
	float shadow=exp(-max(0.,r-3.28)*1.46);
	ALBEDO=vec3(.003,.011,.029)+vec3(.014,.069,.11)*ring;
	ALPHA=.966*shadow;
}
