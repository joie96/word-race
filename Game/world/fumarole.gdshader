shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
uniform float wind = 0.;
varying vec3 plume;
varying flat int ash;

void vertex() {
	ash = INSTANCE_ID<9 ? 0 : 1;
	vec3 seed = INSTANCE_CUSTOM.xyz;
	vec3 offset = MODEL_MATRIX[3].xyz;
	float t = fract(seed.x + wind * (ash==1 ? .57+.23*seed.y : .138+.14*seed.y));
	float speed = 1.57 - .64 * seed.x;
	vec2 size;
	if (ash==1) {
		offset += vec3(-.69+5.*(seed.z-.5),0.,1.4+seed.y*3.1)*t*2.;
		offset.y += (4.*t*(1.-t))*(1.9+seed.y*5.7);
		size=vec2(.09,.24)*speed;
	} else {
		offset += vec3(-4.+1.8*seed.x,12.+13.*seed.y,1.8+seed.z*3.)*t;
		size=vec2(8.,13.) * speed*(.44+1.31*t);
	}
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2],vec4(offset,1.));
	VERTEX.xy *= size;
	plume=vec3(t,seed.y,seed.z);
}
void fragment() {
	vec2 uv=UV-.5;
	float t=plume.x;
	float fade=smoothstep(.03,.24,t)*(1.-smoothstep(.42,.99,t));
	float soft=1.-smoothstep(.026,.25,dot(uv,uv));
	if(ash==0) {
		vec4 noise=texture(fields,uv*.47+plume.yz+vec2(.013,.18)*t);
		float cloud=smoothstep(.25,.68,.38*noise.g+.62*noise.r);
		ALBEDO=mix(vec3(2.61,.388,.013),vec3(.269,.195,.213),smoothstep(.04,.44,t))*(noise.r+.46);
		ALPHA=.46*soft*fade*cloud;
	} else {
		ALBEDO=vec3(5.,1.3+.64*plume.y,.027)*(1.-.6*t);
		ALPHA=soft*fade;
	}
}
