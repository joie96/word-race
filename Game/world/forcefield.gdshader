shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never, fog_disabled;

uniform float age;
uniform float count = 4.;
uniform bool floor_glow = false;

void fragment() {
	float h = 1.0-UV.y;
	bool side = UV.x>1.5;
	float u = side ? UV.x : UV.x*count;
	float aa = min(0.16, max(0.002, fwidth(u)+fwidth(h)));
	float beat = sin(age*5.4);
	if (floor_glow) {
		float power = 1.0-abs(2.0*h-1.0);
		ALBEDO = vec3(1.61,0.027,0.009);
		ALPHA = power*power*0.52;
	} else {
		// Red glass remains readable against bright snow and luminous ramps.
		vec2 cell = vec2(fract(u),h)-vec2(0.5);
		float limit = 1.0-smoothstep(0.983,1.004,h);
		float edge = min(h,abs(1.0-h));
		if (!side) edge = min(edge,min(u,count-u));
		float rim = 1.0-smoothstep(0.012,0.024+aa,edge);
		float d = abs(abs(cell.y)-abs(cell.x));
		float cross_line = (1.0-smoothstep(0.048,0.061+aa,d))*(1.0-smoothstep(0.31,0.35+aa,abs(cell.x)));
		if (side) {
			float stripe = fract(u*2.0-h*0.53);
			float hazard = (smoothstep(0.21,0.26+aa,stripe)-smoothstep(0.48,0.53+aa,stripe))*(1.0-smoothstep(0.32,0.4,abs(cell.y)));
			cross_line = hazard*smoothstep(9.0,20.0,u);
		}
		float scan = 0.5+0.5*sin(TAU*(h*21.0-age*1.4))*(1.0-smoothstep(0.009,0.036,fwidth(h)));
		float sweep = max(0.0,1.0-abs(fract(h-age*0.55)-0.58)*13.0);
		vec3 glass = vec3(0.62+0.21*scan+0.34*sweep,0.003,0.009);
		ALBEDO = mix(glass,vec3(2.1,0.24,0.09),rim);
		ALBEDO = mix(ALBEDO,vec3(2.92,1.17+0.14*beat,0.76),cross_line);
		// Hide directional arrows and bright jump strips behind a closed
		// entrance. The long curtain on a bank remains translucent.
		ALPHA = limit*(side ? mix(0.84,0.98,max(cross_line,rim)) : 1.0);
	}
}
