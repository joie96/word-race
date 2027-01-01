shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color;
varying vec3 seed;
varying float mist;

void vertex(){
	seed=INSTANCE_CUSTOM.xyw;
	float size=(.81+.7*seed.y+2.48*seed.x)*(.75+.42*INSTANCE_CUSTOM.z);
	float phase=seed.z*(seed.x*1.55+seed.y*3.1);
	vec2 offset=mat2(vec2(cos(phase),sin(phase)),vec2(-sin(phase),cos(phase)))*VERTEX.xy;
	vec4 centre=VIEW_MATRIX*vec4(MODEL_MATRIX[3].xyz,1.);
	mist=smoothstep(1.75,6.53,-centre.z)*(.63+.226*INSTANCE_CUSTOM.y);
	centre.xy+=size*offset;
	POSITION=PROJECTION_MATRIX*centre;
}

void fragment(){
	vec2 p=UV-.5;
	vec3 plume=texture(fields,UV*.481+seed.y+vec2(seed.x*.154,.0)).rgb;
	vec3 curl=texture(fields,UV*.184+plume.rg*.366+vec2(.411,seed.y-.154*seed.x)).rgb;
	float radius=length(p+.286*(plume.gb-.5)+.19*(curl.gb-.5));
	float falloff=(1.-smoothstep(.0,.482,radius))*(1.-smoothstep(.33,.51,length(p)));
	ALBEDO=tint*(.394+.42*plume.r+.18*curl.r);
	ALPHA=COLOR.a*mist*falloff*smoothstep(.03,.81,curl.g)*(.146+.75*plume.b+.48*curl.g);
}
