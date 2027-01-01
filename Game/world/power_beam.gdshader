shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;

uniform float wind = 0.;
uniform bool temple = false;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
varying vec3 local_p;

void vertex(){
	local_p=VERTEX;
}

void fragment(){
	float h=abs(local_p.y);
	float uv=atan(local_p.z,local_p.x+.00001)*.15915494;
	float speed=wind*24.;
	float core=abs(dot(normalize(NORMAL),normalize(VIEW)));
	vec2 field=texture(fields,vec2(uv,h*.008+wind*.025)).rg;
	float striation=sin((h+speed)*1.886+field.g*.779)*.5+.5;
	float pulse=pow(.5+.5*sin((h+speed)*.153),6.);
	float body=1.-smoothstep(127.,335.,h);
	float hot=1.-smoothstep(25.,55.,h);
	vec3 gas=mix(vec3(.006,.161,.283),vec3(.048,.82,1.41),core*core);
	ALBEDO=gas*(.67+.26*striation+.276*field.r+.21*pulse+.64*hot);
	ALPHA=body*smoothstep(.04,.31,core)*.523;
	if(temple){
		vec2 flow=vec2(uv,local_p.y*.023+wind*.237);
		vec2 wash=texture(fields,flow*vec2(4.,.54)).rg;
		float shaft=smoothstep(.53,.87,texture(fields,flow*vec2(8.,.14)+wash*.041).g);
		float stator=pow(.5+.5*cos(TAU*24.*uv),12.);
		float foil=1.-core;
		float line=pow(.5+.5*cos((local_p.y+wind*3.)*25.),6.);
		ALBEDO=mix(vec3(.004,.006,.743),vec3(.007,.278,1.619),wash.r*.7+shaft*.48+.66*foil);
		ALBEDO+=vec3(.049,.814,1.66)*(stator*.74+shaft+.19*line);
		ALPHA=clamp(.321+.25*foil+.21*shaft,.0,1.);
	}
}
