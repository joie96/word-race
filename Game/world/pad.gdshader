shader_type spatial;
render_mode cull_disabled;
#include "contact.gdshaderinc"
uniform float time = 0.;
varying vec3 world_pos;
void vertex(){
	world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 uv = UV;
	float x = abs(uv.x);
	float y = abs(uv.y);
	float d = max(x,y);
	float trim = smoothstep(.857,.884,d);
	float rim = smoothstep(.924,.947,d);
	float wave = .5+.5*cos(time*8.-uv.y*8.);
	float arrow = abs(fract((uv.y+x*.26)*1.58+.5)-.5);
	float dash = (1.-smoothstep(.153,.18,arrow))*(1.-smoothstep(.78,.801,d));
	vec3 hull = mix(vec3(.006,.081,.67),vec3(.11,.47,1.),trim);
	ALBEDO = mix(mix(hull,vec3(.73,.93,1.),dash),vec3(.03,.07,.17),rim);
	EMISSION = vec3(.005,.20,.89)*(1.-rim)+vec3(.21,1.14,2.4)*dash*(.72+wave)+vec3(.06,.68,1.52)*(trim-rim);
	float contact=shade_at(world_pos,CAMERA_VISIBLE_LAYERS);
	ALBEDO *= 1.-contact;
	EMISSION *= 1.-.91*contact;
	SPECULAR = .54*(1.-contact);
	METALLIC = .44;
	ROUGHNESS = .18;
}
