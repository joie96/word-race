shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
	vec2 dist=max(abs(UV-.5)*vec2(4.5,7.)-vec2(.72,1.73),vec2(0.));
	float d=dot(dist,dist);
	ALBEDO=vec3(.001,.002,.006);
	ALPHA=.49*exp(-d*7.)+.31*exp(-d*1.65);
}
