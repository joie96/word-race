shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
uniform bool cloudbank = false;
uniform float wind = 0.;
uniform vec3 vapor_color : source_color = vec3(.83,.89,1.);
uniform float opacity = 1.;
varying float seed;

void vertex() {
	seed = MODEL_MATRIX[3].x*.283+MODEL_MATRIX[3].z*.14;
	// Camera-facing quads, with a separate billboard matrix for every split view.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 uv = UV-.5;
	float x = uv.x;
	float alt = 1.-UV.y;
	vec3 tint = vec3(.32,.23,.265);
	float alpha = 0.;
	if (cloudbank) {
		vec3 vapor = texture(fields,vec2(wind*.002+seed,seed)+vec2(.72,.35)*uv).rgb;
		float fill = 1.-smoothstep(.06,.25,dot(uv,uv));
		alpha = fill*smoothstep(.22,.74,.72*vapor.r+.28*vapor.g)*.79;
		tint = vapor_color*mix(.36,1.14,clamp(alt+vapor.g*.17,0.,1.));
	} else {
		uv.y += wind*.058;
		vec3 vapor = texture(fields,uv*vec2(.42,.51)+vec2(seed)).rgb;
		x += .18*alt + .087*(vapor.r-.5);
		float column = exp(-x*x/(.004+.053*alt*alt));
		alpha = column*smoothstep(.0,.11,alt)*(1.-smoothstep(.41,.97,alt));
		alpha *= .41*smoothstep(.05,.81,vapor.r*.5+vapor.g*.5);
		tint = mix(tint,vec3(1.41,.84,.59),vapor.g*.52+alt*.35);
	}
	ALBEDO=tint;
	ALPHA=alpha*opacity*smoothstep(14.,55.,-VERTEX.z);
}
