shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
void fragment(){
	vec2 d=abs(UV*2.-1.);
	float panel = length(max(d-vec2(.41,.37),vec2(0.)));
	float soft = exp(-3.13*dot(d,d));
	ALBEDO=vec3(.004,.003,.012);
	ALPHA=.65*(1.-smoothstep(.0,.181,panel))+.26*soft;
}
