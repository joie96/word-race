shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// The whale has a vertical fluke stroke and independent pectoral fins.
// UV2 marks the peduncle or free arms, then the fins or mantle.
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D shell : filter_linear_mipmap;
uniform int creature = 0;
uniform float wind;
varying vec3 world_p;
varying vec3 local_p;

mat2 bend(float theta){
	float c=cos(theta),s=sin(theta);
	return mat2(vec2(c,s),vec2(-s,c));
}
void vertex(){
	vec3 p=VERTEX;
	local_p=p;
	if(creature==0){
		float stroke=1.56*wind;
		float weight=UV2.x;
		float beat=.342*sin(stroke+p.z*2.83);
		mat2 tilt=bend(weight*beat);
		vec2 hinge=vec2(.03,-.21);
		VERTEX.yz=hinge+tilt*(p.yz-hinge);
		NORMAL.yz=tilt*NORMAL.yz;
		TANGENT.yz=tilt*TANGENT.yz;
		BINORMAL.yz=tilt*BINORMAL.yz;
		float fin=(.15*sin(wind*1.03+p.x*.39)+.106)*UV2.y*sign(p.x);
		mat2 sway=bend(fin);
		vec2 shoulder=vec2(.17*sign(p.x),-.03);
		VERTEX.xy=shoulder+sway*(VERTEX.xy-shoulder);
		NORMAL.xy=sway*NORMAL.xy;
		TANGENT.xy=sway*TANGENT.xy;
		BINORMAL.xy=sway*BINORMAL.xy;
	}else if(creature==1){
		float breath=sin(wind*1.57-.67*p.y);
		float phase=p.x*3.3+p.z*2.8+wind*1.8-3.1*p.y;
		VERTEX.xz*=1.+.037*breath*UV2.y;
		VERTEX.y+=.023*breath*UV2.y;
		VERTEX.x+=UV2.x*.041*sin(phase);
		VERTEX.z+=.072*UV2.x*cos(phase);
		VERTEX.y+=UV2.x*.087*sin(phase*1.16);
	}else{
		// The underside can move only inside the clearance between
		// the suction cups and the outside of the pressure hull.
		// Slip tangentially along the glass. The rolled rims and the
		// skin share a single deformation at any given station.
		VERTEX+=(COLOR.rgb*2.-1.)*(.741*sin(wind*1.07-UV2.x*.064)+.181*sin(wind*1.91+UV2.x*.141));
	}
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	vec3 pigment;
	if(creature<2){
		pigment=texture(skin,UV).rgb;
		vec3 coat=texture(shell,UV).rgb;
		NORMAL_MAP=texture(relief,UV).xyz;
		NORMAL_MAP_DEPTH=.82;
		ROUGHNESS=clamp(.17+.51*coat.g,.26,.67);
		AO=mix(.66,1.,coat.r);
		if(creature==0){
			pigment=mix(vec3(.006,.026,.067),vec3(.69,.86,.96),smoothstep(.0,.54,dot(pigment,vec3(.24,.57,.19))));
			pigment+=.127*texture(skin,UV).rgb;
		}else{
			pigment*=vec3(1.3,1.08,1.39);
			vec3 iris=vec3(1.03,.633,.05)*smoothstep(.119,.296,pigment.r-pigment.b);
			pigment+=iris*.49;
		}
	}else{
		float band=UV.x*6.2831853;
		float fold=.5+.5*cos(UV.y*7.7+sin(band*5.+.56*sin(6.31*UV.y)));
		float edge=smoothstep(.12,.95,abs(2.*UV.x-1.));
		float spots=smoothstep(.79,.97,.56*fold+.44*cos(13.*band+UV.y*3.1));
		pigment=mix(vec3(.124,.013,.183),vec3(.439,.055,.176),.15+.62*(1.-edge)+.24*fold);
		pigment+=spots*vec3(.235,.057,.024);
		pigment*=.97+.1*sin(UV.y*18.+sin(7.*band));
		ROUGHNESS=.42+.11*fold;
		if(UV2.y>.5){
			float rim=smoothstep(.02,.36,UV.y)*(1.-smoothstep(.59,.82,UV.y));
			vec3 hub=mix(vec3(.267,.029,.084),vec3(.093,.008,.057),smoothstep(.68,.92,UV.y));
			pigment=mix(hub,vec3(.933,.347,.176),rim);
			ROUGHNESS=.44-.15*rim;
		}
	}
	float ripples=sin(world_p.x*.921+world_p.z*.214+wind*.84+sin(world_p.z*.62));
	ripples+=sin(world_p.z*.739-world_p.x*.339+sin(world_p.x*.59+wind*.46));
	float caustic=pow(max(0.,1.-abs(ripples)),6.);
	ALBEDO=pigment*(.83+.18*caustic);
	SPECULAR=.36;
	EMISSION=pigment*(vec3(.131,.169,.205)+vec3(.047,.24,.31)*caustic);
	RIM=.48;
	RIM_TINT=.54;
}
