shader_type spatial;
render_mode cull_disabled,unshaded,depth_draw_never,fog_disabled;
uniform sampler2D fields: filter_linear_mipmap,repeat_enable;
uniform int pattern;
uniform float wind;
uniform float reach;
varying flat vec3 centre;
void vertex(){
	centre=MODEL_MATRIX[3].xyz;
	// These are celestial directions, independent of translation. Keep them
	// at the reversed-Z far plane even as the racer crosses the next bridge.
	vec3 dir=mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*VERTEX;
	POSITION=PROJECTION_MATRIX*vec4(dir,1.);
	POSITION.z=0.000001*POSITION.w;
}
void fragment(){
	float approach=distance(CAMERA_POSITION_WORLD,centre)/reach;
	if(approach>=2.61)discard;
	vec2 q=UV*2.-1.;
	float d=length(q);
	if(d>1.) discard;
	float t=wind*.049;
	float phase=UV2.x;
	vec2 normal=q/max(.001,d);
	float haze=texture(fields,normal*.27+t*.17).g;
	float rays=texture(fields,normal*3.1+t*.3).b*.7+texture(fields,normal*7.1-t*.37).g*.3;
	float flare=exp(-max(.0,d-.41)*6.)*(.44+.66*haze+.27*rays);
	float border=1.-smoothstep(.78,.997,d);
	float mask=1.-smoothstep(.404,.416,d);
	vec3 sun=phase>.5?vec3(.39,.922,2.1):vec3(2.16,.83,.126);
	vec3 colour;
	float opacity;
	if(pattern==3){
		// Bent emission at the edge of a drifting accretion disk. The
		// far side rises over the shadow and is visible again underneath.
		float a=-.21;
		vec2 uv=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*q;
		float bend=sqrt(max(0.,.137-uv.x*uv.x*.67));
		vec2 result=vec2(uv.x,uv.y*4.9);
		float y=length(result);
		float cut=smoothstep(.22,.38,y);
		float axis=sin(y*96.+t*9.)*.28+texture(fields,result*.91-t*.3).g;
		float disc=exp(-abs(uv.y)*11.)*cut*(1.-smoothstep(.54,.91,y));
		float secondary=abs(uv.y)-bend*(uv.y>0.?1.:.77);
		float secondary_img=exp(-abs(secondary)*30.)*(1.-smoothstep(.29,.55,abs(uv.x)));
		float photon=exp(-abs(d-.258)*117.);
		float horizon=1.-smoothstep(.244,.252,d);
		float beam=(disc*(.32+.94*axis)+secondary_img*.7+photon*1.07)*(.27+.5*haze+.7*(1.-uv.x));
		colour=vec3(.009,.001,.031)+vec3(1.48,.57,1.2)*beam+vec3(.346,.096,.703)*flare;
		colour=mix(colour,vec3(.001,.001,.012),horizon);
		opacity=max(horizon,clamp(beam*2.7+.23*flare,.0,1.));
	}else{
		float z=sqrt(max(.0,.41*.41-d*d));
		float noise=texture(fields,q*2.68+t*.81+z*.51).g;
		colour=sun*(.68+flare+rays*flare*.32)+mask*(.3+noise)*vec3(1.53,1.38,.97);
		opacity=max(mask,flare);
		if(pattern==1){
			vec2 off=vec2(.017*sin(.31*wind),.013);
			float eclipse=1.-smoothstep(.382,.394,length(q+off));
			colour=mix(colour,vec3(.022,.014,.042),eclipse);
		}
	}
	ALBEDO=colour;
	ALPHA=min(1.,opacity)*border*(1.-smoothstep(1.06,2.61,approach));
}
