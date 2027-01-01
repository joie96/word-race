shader_type spatial;
render_mode cull_back,unshaded,blend_mix,depth_draw_never,shadows_disabled,fog_disabled;
// Smoke in the lee of the harbour tower. Integrate along a tilted volume,
// so the plume retains depth as a player jumps past on either side.
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
uniform float wind;
uniform int samples = 14;
varying flat vec3 eye;
varying vec3 face;

void vertex(){
	eye=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
	face=VERTEX;
}

void fragment(){
	vec3 dir=normalize(face-eye);
	vec3 extent=vec3(34.,71.,37.);
	bvec3 fixed_axis=lessThan(abs(dir),vec3(.00001));
	vec3 limit=(sign(dir)*extent-face)/mix(dir,vec3(.00001),fixed_axis);
	limit=mix(limit,vec3(1000.),fixed_axis);
	float stride=min(limit.x,min(limit.y,limit.z))/float(samples);
	vec3 p=face+vec3(0.,65.,9.)+dir*(stride*.5);
	float weight=0.;
	vec3 color=vec3(0.);
	for(int j=0;j<samples;j++){
		float u=clamp(p.y/128.,0.,1.);
		float phase=p.y*.027-wind*.238;
		float shear=12.7*(1.-exp(-p.y*.12))-17.*u*u+2.18*u*sin(phase*6.);
		vec2 local=p.xz-vec2(-7.*u+3.46*u*sin(phase*4.113),shear);
		vec2 q=vec2(phase*.56,local.x*.014+local.y*.011);
		vec3 puff=textureLod(fields,q*.706+local.y*vec2(.009,-.007),4.21).rgb;
		vec2 flick=textureLod(fields,vec2(q.x*1.611-local.y*.026,q.y*.34+local.y*.044)
					+.054*(puff.rg-.5),3.72).gr;
		float gust=.54*puff.r+.264*puff.g+.196*flick.g;
		float swell=(5.94+u*24.8)*(1.+.242*sin(phase*3.47)+.118*sin(phase*8.15));
		vec2 offset=local+swell*(1.038*(puff.gb-.5)+.395*(flick-.5))*smoothstep(.0,.163,u);
		float r=length(offset)/swell;
		float cloud=(1.-smoothstep(.061,.976,r))*smoothstep(.121,.737,gust);
		float throat=(1.-smoothstep(.29,1.08,r))*(1.-smoothstep(2.,11.,p.y));
		float w=max(cloud,throat)*smoothstep(-2.31,.43,p.y)*(1.-smoothstep(.373,1.,u));
		float haze=1.-exp(-w*stride*.342);
		vec3 ash=mix(vec3(.006,.004,.014),vec3(.037,.022,.031),gust);
		vec3 rim=vec3(.414,.159,.048)*smoothstep(.32,.731,r)*smoothstep(-.63,.88,offset.y/swell);
		color+=(1.-weight)*haze*(ash+rim);
		weight+=(1.-weight)*haze;
		p+=dir*stride;
	}
	ALBEDO=mix(color/max(.001,weight),vec3(.352,.168,.107),smoothstep(193.,1220.,distance(eye,face)));
	ALPHA=.961*weight;
}
