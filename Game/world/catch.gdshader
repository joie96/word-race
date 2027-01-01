shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float t = 0.;
uniform bool banked = false;
uniform bool flight = false;

void fragment() {
	vec2 p = UV*2.-1.;
	float r = length(p);
	float angle = atan(p.y,p.x+.00001);
	float wave = r-.23-.65*t;
	float flare = exp(-wave*wave*170.)*.67+exp(-wave*wave*1860.);
	float sparks = pow(max(cos(angle*17.+t),0.),27.);
	float pool = exp(-pow(abs((r-.21-t*(.49+.15*sin(angle*11.)))*9.),2.));
	vec3 amber = banked ? vec3(.28,.65,1.) : vec3(1.,.43,.017);
	if(flight){
		flare *= .247;
		sparks *= .789;
	}
	ALBEDO = amber*(flare+sparks*pool*2.46)+vec3(1.,.91,.54)*sparks*pool;
	ALPHA = (1.-t)*(1.-smoothstep(.84,.99,r));
}
