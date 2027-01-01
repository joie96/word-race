shader_type spatial;
render_mode cull_disabled, unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

uniform float age;
uniform float charge = 0.;
uniform float burst = 0.;
uniform bool hood = false;

float hash(vec2 p){
	vec3 a = fract(p.xyx*vec3(.103,.273,.125));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

float swirls(vec2 p){
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}

void fragment(){
	vec2 p = (vec2(UV.x,1.-UV.y)-vec2(.5,.4))*vec2(2.4,2.38);
	p.y += .14;
	float t = age*4.;
	float y = p.y;
	float flicker = sin(6.*y-1.6*t)*.06+sin(11.*y-t)*.05;
	p.x += flicker*max(y,0.);
	vec2 flow = p*vec2(4.,2.) - vec2(.37*t,t);
	float f = swirls(flow)*.56+swirls(2.1*flow+vec2(2.7,-.5*t))*.31+swirls(4.5*flow)*.13;
	vec2 base = vec2(p.x*1.83,(y-.18)*1.59);
	float r = length(base);
	float tongue = length(vec2(p.x*1.87,(y-.38)*(y<.38?2.45:.73)));
	float flame = min(r*.96,tongue+.14)+(.5-f)*(.26+.93*max(0.,y));
	float glow = 1.-smoothstep(.0,1.58,flame);
	float core = 1.-smoothstep(.33,.86,flame);
	float flare = 1.-smoothstep(.56,.96,flame);
	float plume = 1.-smoothstep(.76,1.,abs(UV.x-.5)*2.);
	vec3 heat = vec3(.87,.037,.002)*flare + vec3(1.,.049,.001)*glow*.42;
	heat += vec3(2.,.84,.016)*core+vec3(3.,2.72,1.05)*smoothstep(.55,.9,core);
	if (hood){
		float phi = atan(base.y,base.x);
		float rays = pow(abs(sin(phi*8.+sin(2.2*t+3.*phi)*.32)),18.);
		rays *= (1.-smoothstep(.54,1.2,r))*(.4+f);
		heat *= vec3(.51,.21,.036);
		heat += vec3(1.41,.84,.21)*rays*1.86;
		heat *= 1.-smoothstep(.25,1.39,r);
	}
	float pulse = (1.-smoothstep(.01,.12,abs(r-.73-burst*1.1)))*(1.-burst);
	ALBEDO = heat+vec3(1.85,.56,.05)*pulse;
	ALPHA = smoothstep(.72,2.89,-VERTEX.z)*clamp(charge*plume*smoothstep(.0,.11,UV.y)*smoothstep(.0,.12,1.-UV.y),0.,1.);
}
