shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled,blend_add;
uniform int pattern;
uniform float intensity=1.;
uniform float wind;
uniform float reach;
varying flat float live;
varying flat float gain;

float rand1(float n){
	return fract(sin(n*.8731+3.831)*1748.3);
}
void vertex(){
	float id=UV2.x;
	float seed=rand1(id+13.54);
	float size=UV2.y;
	// All vertices of the streak share one head position. The trailing
	// samples evaluate the same parabola at progressively earlier times.
	float t=fract(wind*(pattern==1?.187+.073*seed:.241+.124*seed)+rand1(id));
	if(pattern==2) {
		// Moving clusters originate below the lip, clear the caldera
		// and come back down among the lava streams. No road contact.
		float episode=wind*.167+floor(id*.125)*.089;
		t=fract(episode+rand1(id)*.06);
	}
	float elapsed=UV.y;
	float u=t-elapsed*(pattern==1?.216:.053);
	vec3 at=VERTEX;
	vec3 speed;
	if(pattern==1){
		at+=vec3((u-.41)*319.,-174.*u,32.*u);
		speed=vec3(319.,-174.,32.);
	}else if(pattern==2){
		float az=rand1(id+33.)*6.2831853;
		vec3 h=vec3(cos(az),0.,sin(az))*(23.+rand1(id+2.)*41.);
		float peak=(25.+64.*seed)*intensity;
		float x=u*1.35;
		at+=h*x+vec3(0.,4.*peak*x*(1.-x),0.);
		speed=h+vec3(0.,4.*peak*(1.-2.*x),0.);
	}else{
		vec3 h=vec3((rand1(id+5.)-.46)*31.,0.,(rand1(id+8.)-.5)*53.);
		float peak=52.+95.*seed;
		at+=h*u+vec3(0.,4.*peak*u*(1.-u),0.);
		speed=h+vec3(0.,4.*peak*(1.-2.*u),0.);
	}
	vec3 across=cross(normalize(speed),normalize((inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz-at));
	VERTEX=at+across*(UV.x*2.-1.)*size*(1.17-.87*elapsed);
	float d=distance(CAMERA_POSITION_WORLD,MODEL_MATRIX[3].xyz);
	live=(1.-smoothstep(reach*1.1,reach*2.53,d))*smoothstep(0.,.137,t)*(1.-smoothstep(.76,.994,t));
	if(pattern==2){
		float surge=.5+.5*sin(wind*1.73+.37);
		live*=smoothstep(.032,.122,t)*(1.-smoothstep(.72,.897,t))*(.32+.68*surge);
	}
	gain=seed;
}
void fragment(){
	float x=abs(UV.x*2.-1.);
	float spark=1.-smoothstep(.06,.73,x);
	float core=exp(-19.*UV.y)*spark;
	vec3 tail=pattern==1?mix(vec3(.54,.42,1.37),vec3(.17,1.03,1.57),gain):vec3(2.42,.156,.013);
	vec3 head=pattern==1?vec3(3.93,3.98,3.18):vec3(4.23,1.76,.062);
	ALBEDO=tail+core*head;
	ALPHA=live*pow(clamp(1.-UV.y,.0,1.),2.)*(.54*spark+.42*(1.-x*x));
}
