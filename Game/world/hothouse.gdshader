shader_type spatial;
render_mode cull_disabled, depth_draw_never, diffuse_burley, specular_schlick_ggx;

uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
uniform bool wire = false;
uniform float wind = 0.;
varying vec3 world_p;
varying vec3 model_p;

void vertex() {
	model_p = VERTEX;
	world_p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

float knit(float x, float w) {
	float pix = max(fwidth(x), .001);
	float z = abs(fract(x+.5)-.5);
	return mix(1.-smoothstep(w-.48*pix, w+.48*pix, z),2.*w, smoothstep(.26,.65,pix));
}

void fragment() {
	vec3 p = world_p;
	if(wire) {
		vec2 uv = vec2(p.x+p.z,p.x-p.z)*1.063;
		float x = knit(uv.x,.044);
		float y = knit(uv.y,.044);
		float z = max(knit(uv.x/7.,.015),knit(uv.y/7.,.015));
		ALBEDO = vec3(.132,.134,.148);
		METALLIC = .51;
		ROUGHNESS = .47;
		ALPHA = clamp(x+y+z,.0,1.)*.95;
	} else {
		// Inset grid, soft silver condensation and slowly running droplets.
		float lengthwise = atan(model_p.x,model_p.z)*(48./TAU);
		vec2 q = vec2(lengthwise*2.,p.y*.113);
		float frame = max(knit(q.x,.012),knit(q.y,.011));
		vec2 uv = vec2(q.x*.74,q.y*.16);
		float drops = texture(fields,uv+vec2(.0,wind*.0023)).b;
		float bank = smoothstep(.22,.91,texture(fields,uv*.19).g);
		float rim = pow(1.-abs(dot(VIEW,NORMAL)),3.);
		float run = pow(drops,3.)*bank;
		ALBEDO = mix(vec3(.067,.37,.31),vec3(.39,.61,.69),clamp(frame+run+rim,.0,1.));
		METALLIC = .26;
		ROUGHNESS = .124+run*.31;
		CLEARCOAT = .94;
		EMISSION = vec3(.043,.112,.127)*(.45+bank+rim);
		ALPHA = clamp(.152+frame*.64+run*.38+rim*.59,.0,.87);
	}
}
