shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform float wind = 0.;

void fragment(){
	float phase=fract(wind*.337+UV2.x);
	float discharge=smoothstep(.02,.067,phase)*(1.-smoothstep(.102,.208,phase));
	float energy=discharge*UV2.y;
	// Infrequent, local arcs. Neither exposure nor scene illumination flashes.
	float edge=abs(UV.x);
	float width=max(.003,fwidth(edge));
	float core=(1.-smoothstep(.052,.126+min(.45,width*.73),edge))*min(1.,.276/width);
	float taper=smoothstep(.0,.13,UV.y)*(1.-smoothstep(.66,1.,UV.y));
	float halo=pow(1.-clamp(edge,.0,1.),3.);
	ALBEDO=vec3(.247,.489,1.)*halo*1.44+vec3(3.21,4.36,5.63)*core;
	ALPHA=energy*taper;
}
