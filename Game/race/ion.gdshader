shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;

// One continuous two-sided strip per streamer. UV.x measures distance from
// its centre, UV.y selects a profile. No stacked flat ribbons or hard borders.
uniform float age = 0.;
void fragment() {
	float x = abs(UV.x);
	float t = clamp(COLOR.a,0.,1.);
	float falloff = exp(-x*x*4.6)*(1.-smoothstep(.76,1.,x));
	if(UV.y > 4.5){
		float vein=exp(-x*x*35.);
		ALBEDO=COLOR.rgb*(.78*falloff+1.76*vein)+vec3(.11,.16,.29)*vein*vein;
		ALPHA=t;
	} else if(UV.y > 3.5){
		ALBEDO=COLOR.rgb*(.84*falloff+1.22*exp(-x*x*15.));
		ALPHA=t;
	} else if(UV.y > 2.5){
		float skirt=exp(-x*x*10.);
		float flux=.9+.1*sin(age*34.+x*9.);
		ALBEDO=COLOR.rgb*(1.39*skirt+1.28*falloff)*flux;
		ALPHA=t;
	} else if(UV.y > 1.5){
		float vein = exp(-x*x*15.);
		ALBEDO = COLOR.rgb*(2.5*falloff+.87*vein)+vec3(.11,.19,.52)*vein;
		ALPHA = t;
	} else if(UV.y > .5){
		float curl = sin(t*26.-age*10.)*.009+sin(t*57.+age*15.)*.012;
		x = abs(UV.x+curl);
		float ring = exp(-pow(abs(4.5*x-1.),2.)*4.);
		vec3 gold = vec3(2.61,.287,.001)*exp(-x*x*7.9)+vec3(2.52,1.694,.001)*exp(-x*x*38.);
		gold += vec3(.37,.193,.002)*ring + vec3(1.47,1.704,.018)*exp(-x*x*174.);
		ALBEDO = gold;
		ALPHA = t*(1.-smoothstep(.54,.97,x));
	} else {
		float core = exp(-x*x*58.);
		ALBEDO = COLOR.rgb*(.44*falloff+2.35*core)+vec3(.62,.67,.95)*core*core*.62;
		ALPHA = t;
	}
	ALPHA *= smoothstep(.33,1.82,-VERTEX.z);
}
