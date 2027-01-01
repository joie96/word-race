shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// World-anchored particles, repeated only beyond the visible radius. The same
// deterministic field can be sampled by four differently oriented cameras.
uniform int climate;
uniform vec4 glints : source_color=vec4(1.);
uniform float wind = 0.;
uniform float strength = 1.;
uniform float waterline = 0.;
uniform sampler2D fallen : source_color, filter_linear_mipmap, repeat_disable;
uniform bool autumn=false;
varying float leaf_facing;
varying float luminance;
varying float seed;
varying float veil;
varying float depth;
varying float type;

float rand1(float n) {
	vec3 p = fract(vec3(n)*vec3(.1031,.11369,.13787));
	p += dot(p,p.yzx+19.69);
	return fract((p.x+p.y)*p.z);
}

void vertex(){
	float key = float(INSTANCE_ID)+2.17;
	seed = rand1(key+442.);
	float s = rand1(key+311.);
	vec3 grid = vec3(rand1(key),rand1(key+1940.),rand1(key+684.));
	vec3 windspeed = vec3(4.,-.41,2.1);
	vec3 span = vec3(86.,43.,86.);
	float r = .083+.17*s;
	float a = wind*(1.+s*.79)+seed*62.83;
	type = seed;
	vec2 aspect = vec2(1.);
	if(climate==1){
		// Alpine flurries. Snow drifts across the road even at rest.
		windspeed = vec3(-2.87,-2.61-2.67*s,1.31);
		r=.056+s*.126;
		aspect.x=.72;
	}else if(climate==2){
		// Sparks from volcanic updrafts.
		windspeed=vec3(-2.54,2.42+3.*s,1.);
		aspect.x=.45;
		r=.091+s*.134;
	}else if(climate==3){
		// Two scales of air bubbles plus fine sediment.
		windspeed=vec3(.05,1.08+2.23*s,.97);
		r=seed>.76?.067+s*.225:.094+s*.043;
	}else if(climate==4){
		// Suspended sand.
		windspeed=vec3(7.7+s*2.7,-.52,.47);
		aspect.x=1.88;
		r=.071+s*.213;
	}else if(climate==5){
		// Falling leaves and drifting pollen.
		windspeed=vec3(1.71+s*.56,-1.96,.97);
		aspect.y=1.56;
		r=seed<.135 ? .183+s*.172 : .058+s*.133;
	}else if(climate==6){
		// Rain and the edge of a spray plume. Project the velocity into
		// camera space, so streaks keep falling down during a barrel roll.
		windspeed=vec3(-7.-s*3.,-28.-seed*11.,4.7);
		r=.056+s*.037;
		aspect=vec2(.48,9.+seed*6.);
	}else if(climate==7){
		windspeed=vec3(19.+s*9.,-3.1-s*4.,-5.);
		r=.044+.16*seed;
		aspect=vec2(.69,1.98);
	}else if(climate==8){
		windspeed=vec3(7.+seed*3.,-1.-s*1.6,-4.);
		r=.068+.21*s;
		aspect=vec2(.69,1.44);
	}else if(climate==9){
		windspeed=vec3(17.+s*10.,-.81+seed*3.,4.);
		r=.081+s*.181;
		aspect=vec2(.35,2.1);
	}else if(climate==10){
		windspeed=vec3(1.+s*5.,3.+seed*6.,-.97);
		r=.079+s*.118;
		aspect=vec2(.52,1.73);
	}else if(climate==11){
		windspeed=vec3(-.84+s*1.72,.24+.63*seed,1.);
		r=.087+s*.167;
	}
	vec3 p = grid*span + windspeed*wind;
	p += vec3(.32*cos(a),.285*sin(a),.446*cos(a*.79));
	vec3 relative = mod(p-CAMERA_POSITION_WORLD+span*.5,span)-span*.5;
	p = relative+CAMERA_POSITION_WORLD;
	float life = clamp(length(relative/span)*2.,.0,1.);
	float dist = length(relative);
	veil = (1.-smoothstep(.59,.98,life))*smoothstep(2.4,6.6,dist)*strength;
	if(climate==3)veil*=1.-smoothstep(waterline-1.6,waterline,p.y);
	float theta = seed*87.6 + a*(climate==5?1.87:.49);
	mat2 turn = mat2(vec2(cos(theta),sin(theta)),vec2(-sin(theta),cos(theta)));
	vec2 q = VERTEX.xy*r*aspect;
	if(climate==5 || climate==1 || climate==8)q=turn*q;
	if(climate>=6 && climate<=10 && climate!=8){
		vec3 relative_dir=mat3(VIEW_MATRIX)*normalize(windspeed);
		vec2 stream=normalize(vec2(.001,.002)+relative_dir.xy);
		q=vec2(stream.y,-stream.x)*q.x+stream*q.y*max(.18,length(relative_dir.xy));
	}
	leaf_facing=0.;
	if(climate==5 && seed<.135){
		// Curl the margins. The spin and seesaw happen in world space so
		// two drivers see the same leaf from their respective viewpoints.
		float yaw=seed*312.+wind*(.92+s*1.36)+sin(a*.71)*.81;
		float wobble=.82*cos(a*1.93)+.19*sin(a*.77+2.);
		float dip=.45+1.14*sin(a*1.43+54.*seed);
		vec3 h=vec3(cos(yaw),0.,sin(yaw));
		vec3 v=vec3(-h.z,0.,h.x);
		vec3 axis=h*cos(wobble)+vec3(0.,sin(wobble),0.);
		vec3 b=v*sin(dip)+cross(v,axis)*cos(dip);
		vec3 n=cross(axis,b);
		vec2 blade=VERTEX.xy*r*vec2(.879,1.58);
		float lip=abs(blade.x)*.207+blade.y*blade.y*.293/r;
		vec3 center=p+r*vec3(.29*sin(a),.34*cos(a*2.7),.28*cos(a));
		VERTEX=(VIEW_MATRIX*vec4(center+b*blade.x+axis*blade.y+n*lip,1.)).xyz;
		leaf_facing=n.y;
	}else{
		VERTEX = (VIEW_MATRIX*vec4(p,1.)).xyz + vec3(q,.0);
	}
	NORMAL = vec3(0.,0.,1.);
	luminance = (.66+.34*sin(a))*mix(.6,1.,s);
	depth = smoothstep(13.,38.,-VERTEX.z);
}

void fragment(){
	vec2 p = UV*2.-1.;
	float d = length(p);
	float blur = exp(-d*d*3.46);
	float cut = 1.-smoothstep(.46-depth*.25,.99,d);
	vec3 colour=vec3(.93,.75,.51);
	float alpha=blur*.49;
	if(climate==1){
		colour=vec3(.75,.89,1.42);
		alpha=cut*.74+blur*.25;
	}else if(climate==2){
		colour=mix(vec3(.64,.054,.003),vec3(3.86,.79,.035),luminance);
		alpha=blur+cut*.29;
	}else if(climate==3){
		colour=vec3(.52,1.42,1.97);
		alpha=blur*.61;
		if(type>.76){
			float rim = abs(d-.72);
			float glint = length(p+vec2(.31,.43));
			alpha = exp(-rim*rim*42.)*.52 + .65*exp(-glint*glint*23.) + blur*.083;
		}
	}else if(climate==4){
		colour=vec3(1.43,.93,.49);
		alpha=blur*.54;
	}else if(climate==5){
		if(type<.135){
			// Isolate a terminal blade, avoiding neighbouring side leaflets.
			float tile=floor(seed*44.);
			float x=(UV.x-.5)*.443;
			float h=.705+(1.-UV.y)*.286;
			vec2 chart=vec2((mod(tile,3.)+.5+x)*.25,(floor(tile/3.)+1.-h)*.5);
			vec4 pigment=texture(fallen,chart);
			alpha=pigment.a*smoothstep(.662,.688,h-.29*abs(x));
			float tilt=.78+.21*leaf_facing+.21*abs(leaf_facing);
			vec3 tint=autumn?vec3(2.27,.63,.387):vec3(1.47,1.108,.79);
			colour=pigment.rgb*tint*tilt*(.86+.84*luminance);
			colour+=vec3(.11,.076,.008)*abs(leaf_facing)*pigment.r;
		}else{
			colour=vec3(.89,1.37,.164);
			alpha=blur*.39;
		}
	}
	if(climate==6){
		colour=vec3(.73,.92,1.32);
		alpha=blur*.74;
	}else if(climate==7){
		colour=vec3(1.32,1.54,1.73);
		alpha=.63*cut+.31*blur;
	}else if(climate==8){
		colour=mix(vec3(1.43,.123,.19),vec3(1.68,.78,1.14),type);
		alpha=cut*(.58+.42*abs(sin(wind*4.76+type*17.)));
	}else if(climate==9){
		colour=vec3(1.14,.47,.12);
		alpha=blur*.63;
	}else if(climate==10){
		colour=mix(vec3(2.4,.15,.01),vec3(5.,1.16,.19),type);
		alpha=.75*blur+.18*cut;
	}else if(climate==11){
		colour=glints.rgb*(1.97+1.9*luminance);
		alpha=blur*blur*.84;
	}
	ALBEDO=colour;
	ALPHA=clamp(alpha*veil*(.54+.46*luminance),.0,.95);
}
