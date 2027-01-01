shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;

uniform vec3 spectrum : source_color = vec3(.12,.42,1.);
uniform float force = 1.;
uniform float age = 0.;
uniform float pulse = 0.;
varying vec3 shell;

void vertex(){
	shell = VERTEX;
}

void fragment(){
	vec3 p = normalize(shell);
	float n = max(0.,-p.z);
	float rim = pow(max(0.,1.-abs(dot(normalize(NORMAL),normalize(VIEW)))),1.69);
	float theta = atan(p.y,p.x);
	float stripe = n + .035*sin(theta*7.+age*11.) + .009*sin(theta*21.-age*17.);
	float ion = .5+.5*cos(stripe*32.-age*23.);
	float edge = smoothstep(.05,.18,stripe)*(1.-smoothstep(.19,.27,stripe));
	float ripple = smoothstep(.54,.89,ion);
	float energy = force*smoothstep(-.21,.17,-p.z);
	float body = .071 + .093*n + .076*ripple + rim*1.053 + edge*.42;
	ALBEDO = (spectrum*(1.28+1.54*pulse) + vec3(.43,.198,.59)*pow(max(rim,edge),8.)*.41)*body;
	ALPHA = clamp(energy*(.74+.28*ion),0.,1.);
}
