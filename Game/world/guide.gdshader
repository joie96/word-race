shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled, depth_draw_never, fog_disabled;

uniform float wind = 0.;
uniform float reach = 580.;
uniform vec3 tint : source_color;
uniform bool ribbon = false;
varying vec2 p;
varying float facing;

void vertex() {
	float sign_x = UV.x < 11. ? 1. : -1.;
	p = vec2(VERTEX.x*sign_x,VERTEX.y-1.52);
	vec3 dir=normalize(MODEL_MATRIX[2].xyz);
	facing=dot(dir, normalize(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz));
}

// Each projector has exactly three lenses, spaced 1.68 m apart. Confine
// the halo to the light beams. Do not tint the rectangular supporting mesh.
void fragment() {
	vec2 uv = vec2(p.x*.2,p.y/5.75);
	float v = abs(uv.y-(ribbon ? .47 : .522));
	float half_height = ribbon ? .343 : .321;
	float a = uv.x + v*1.03 - half_height*.515;
	// Clamp the *index*, not the distance. A fourth, cropped chevron
	// at the opposite edge is especially conspicuous against bright sky.
	float slot = clamp(floor(a/.568+.5),-1.,1.);
	float axis = abs(a-slot*.568);
	float aa = clamp(fwidth(a)*.58,.001,.122);
	float stroke = mix(.084,.11,smoothstep(128.,390.,-VERTEX.z));
	float d = max((axis-stroke)*.696,v-half_height);
	float ink = 1.-smoothstep(-aa,aa,d);
	float rim = 1.-smoothstep(.007-aa,.016+aa,d);
	float bloom = exp2(min(0.,-d*22.));
	float beam = (uv.x-clamp(round(uv.x/.336),-1.,1.)*.336)/(.026+uv.y*.42);
	float lights = exp2(-beam*beam*1.74-uv.y*13.);
	float chase = .5+.5*cos((slot*.568-wind*.89)*4.2);
	float stripe = sin(uv.y*162.-wind*4.)*(1.-smoothstep(.009,.029,fwidth(uv.y)));
	vec3 edge = tint*(.062+.22*bloom);
	vec3 line = tint*(1.34+.8*chase+.17*stripe)+vec3(.113,.17,.057);
	vec3 glow = mix(edge,line,ink)+tint*.48*bloom*(1.-rim);
	float cover = max(max(.68*rim,ink),.39*bloom);
	glow = mix(glow,vec3(.17,1.31,1.43),lights);
	// The dark keyline keeps lime strokes visible in front of white
	// water, snow and molten rock. Fade crossing lanes from the back.
	vec2 sides = smoothstep(vec2(.881,.426),vec2(.984,.47),abs(uv-vec2(0.,.5)));
	float mask = (1.-sides.x)*(1.-sides.y);
	float fade = ribbon
		? smoothstep(-.02,.224,facing)*smoothstep(3.,11.,-VERTEX.z)
		: smoothstep(.03,.44,facing)*smoothstep(5.,14.,-VERTEX.z);
	fade *= 1.-smoothstep(.72*reach,reach,-VERTEX.z);
	ALBEDO = glow;
	ALPHA = max(cover*mask,lights)*fade;
}
