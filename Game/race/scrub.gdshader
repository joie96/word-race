shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
uniform bool hot = false;
void fragment(){
	float across=abs(UV.x-.5)*2.;
	vec3 f=texture(fields,UV*vec2(.67,.154)).rgb;
	float edge=1.-smoothstep(.59,.98,across+.24*(f.g-.5));
	if(hot){
		float centre=exp(-5.3*across);
		ALBEDO=mix(COLOR.rgb,vec3(.62,1.31,2.1),centre);
		ALPHA=COLOR.a*edge*(.57+.42*centre);
	}else{
		float rib=1.-smoothstep(.07,.14,abs(across-.52)+.08*(f.r-.5));
		ALBEDO=vec3(.008,.015,.029);
		ALPHA=COLOR.a*edge*(.57+.57*f.r-.23*rib);
	}
}
