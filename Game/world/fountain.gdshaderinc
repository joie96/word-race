// A liquid stem, short ejecta that thin as they rise, and detached
// bombs following gravity. Same displaced geometry in all camera views.
// No billboards, texture clipping or shared horizontal end plane.
varying vec3 ember_state;

float vent_random(float k){
	vec3 v=fract(k*vec3(.1031,.1030,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

vec3 lava_spout(vec3 shape,vec2 band,int group,float time,float site,out vec3 burn){
	float id=band.x;
	float sample_id=id+site*55.83;
	float seed=vent_random(sample_id+13.81);
	float sub=vent_random(sample_id+6.78);
	float spin=site*6.2831853;
	float pressure=time*(1.71+.28*site)+spin;
	float pulse=.53*sin(pressure)+.31*sin(pressure*1.717+1.12)+.16*cos(pressure*.63);
	float azimuth=spin+id*2.3999632+seed*.79;
	vec2 axis=vec2(cos(azimuth),sin(azimuth));
	vec2 perp=vec2(-axis.y,axis.x);
	if(group==81){
		bool leader=id<.5;
		float t=shape.y;
		// Pressure waves travel up the liquid instead of stretching
		// the entire column by one scale factor. The side streams
		// leave the centre at different angles and break off first.
		float wave=pressure*2.62-9.78*t+sub*6.;
		float wobble=.53*sin(wave)+.317*cos(2.34*wave+id)+.153*sin(4.41*wave);
		float power=sin(pressure*(.74+.45*sub)+id*2.71);
		float crest=leader?59.+8.25*pulse+2.94*power:31.+29.*seed+9.74*power+5.23*pulse;
		// Individual lips can already be on the falling leg when
		// the central vein breaks. Varying the flight fraction also
		// changes how far a lobe carries sideways before it tears.
		float flight=(.831+.348*seed+.137*power)*t;
		float u=leader?t:flight*(2.-flight);
		float height=-2.3+u*crest;
		float angle=band.y+.44*t+.16*sin(.54*wave);
		float ruffle=.135*sin(3.*angle+.42*wave)+.146*cos(5.*angle+1.72*t+id)+.083*sin(8.*angle-wave);
		float taper=1.-smoothstep(.276,1.,t);
		float lip=1.-smoothstep(.773,.982,t);
		float r=leader?(5.94+1.28*wobble)*(1.-.29*t)*sqrt(taper):
			(1.78+1.92*sub+.85*wobble)*(1.-.636*t)*sqrt(max(.0,1.-t*t));
		r*=(1.+ruffle+lip*.084*sin(wave*2.7+angle*2.));
		float spread=leader?.0:2.17+(4.42+3.74*sub+1.82*power)*flight*(.54+.46*t);
		vec2 bend=vec2(sin(pressure*.97-u*3.23),cos(pressure*.77-u*3.77))*u*1.9;
		bend+=perp*(1.14*t*sin(.83*wave+.94*id));
		vec2 p=bend+axis*spread+shape.xz*r;
		height+=lip*t*(1.58*sin(3.*angle+wave*.4)+.94*wobble);
		burn=vec3(t,seed,wobble*.5+.5);
		return vec3(p.x,height,p.y);
	}

	bool fleck=group==83;
	float speed=vent_random(sample_id+42.2);
	float peak=(fleck?39.:47.)+37.*speed+4.71*seed;
	float life=sqrt(8.*peak/21.);
	float age=(time+site*11.)/life+sub*8.;
	float t=fract(age);
	float event=vent_random(floor(age)+sample_id+31.);
	// Reach is independent of the vehicle or camera. Jolts occur
	// at the buried start of the parabola, never at the apex.
	peak*=.821+.179*event;
	float width=(fleck?16.:13.3)+7.6*seed;
	vec2 range=(axis+perp*(event-.5)*.81)*width;
	vec2 span=range*t;
	float y=4.*peak*t*(1.-t)-2.4;
	vec3 velocity=normalize(vec3(range.x,4.*peak*(1.-2.*t),range.y));
	float radius=(fleck?.102+.223*sub:.334+.756*sub)*(.88+.21*seed);
	float growth=smoothstep(.04,.31,t)*(1.-smoothstep(.84,.995,t));
	float stretch=(fleck?1.18:1.04)+abs(1.-2.*t)*(fleck?2.:3.5);
	vec3 grain=shape+velocity*dot(shape,velocity)*(stretch-1.);
	grain*=radius*growth*(1.+.118*sin(shape.x*8.+shape.y*4.+time*4.45+id));
	burn=vec3(t,seed,sub);
	return vec3(span.x,y,span.y)+grain;
}

void spatter_light(vec3 point,vec3 temp,int group,float secs,out vec3 shade,out vec3 radiance){
	if(group==83){
		shade=vec3(.72,.046,.006);
		radiance=mix(vec3(6.,1.16,.093),vec3(2.47,.152,.013),temp.x);
		return;
	}
	// The stem advects upwards. Detached material cools in flight,
	// revealing black edges around still-yellow fresh tears.
	bool drop=group==82;
	float age=temp.x;
	vec2 section=vec2(point.x-.626*point.z,point.y)*vec2(.079,.032);
	if(!drop)section.y-=secs*.692;
	vec2 warp=texture(fields,section*.79+temp.y*.29).rg-.5;
	vec2 uv=section+.105*warp+temp.y*vec2(.73,.112);
	float ash=texture(fields,uv*vec2(2.71,2.14)).r;
	float magma=sqrt(texture(embers,uv*.88).r);
	float grain=texture(fracture,uv*1.23).a;
	float value=.35*ash+.337*grain+.51*magma+.21*temp.z+.21*warp.g;
	value+=drop?.209-.464*age:.263-.21*age;
	float light=smoothstep(.226,.745,value);
	float heat=smoothstep(.463,1.08,value);
	vec3 red=vec3(3.21,.152,.003);
	vec3 gold=vec3(6.33,1.98,.082);
	shade=mix(vec3(.053,.018,.022),vec3(.786,.045,.009),light);
	radiance=mix(red,gold,heat*heat)*light+.52*vec3(1.,.101,.014)*magma;
}
