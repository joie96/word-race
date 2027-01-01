shader_type spatial;
render_mode cull_disabled;
uniform sampler2D pigment : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D pigment_1 : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D pigment_2 : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D relief_map : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D relief_map_1 : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D relief_map_2 : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D gloss : hint_default_white,filter_linear_mipmap,repeat_enable;
uniform sampler2D gloss_1 : hint_default_white,filter_linear_mipmap,repeat_enable;
uniform sampler2D gloss_2 : hint_default_white,filter_linear_mipmap,repeat_enable;
uniform sampler2D pigment_cells : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D relief_map_cells : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D gloss_cells : hint_default_white,filter_linear_mipmap,repeat_enable;
uniform int species;
uniform float wind;
varying flat int coating;
varying flat float atlas;
varying flat float phase;
varying flat vec2 finish;
varying vec3 world_p;
#include "underlight.gdshaderinc"
#include "ocean_swell.gdshaderinc"

mat2 pitch(float a){
	return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
}

#include "form_mix.gdshaderinc"

void vertex(){
	form_mask=form_coverage(VERTEX_ID,MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	coating=int(round(UV2.x));
	float flags=round(UV2.y);
	finish=vec2(mod(flags,32.),floor(flags/32.))/31.;
	atlas=COLOR.a;
	phase=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(.73,.58)))*193.);
	float angle=wind*(.26+phase*.31)+phase*6.283;
	if(species==30){
		vec4 sea=mooring(MODEL_MATRIX[3].xz,wind);
		mat3 pose=float_pose(mat3(MODEL_MATRIX),sea.xyz);
		VERTEX=pose*VERTEX;
		VERTEX.y+=sea.w/length(MODEL_MATRIX[1].xyz);
		NORMAL=pose*NORMAL;
		TANGENT=pose*TANGENT;
		BINORMAL=pose*BINORMAL;
	}else if(species==27){
		// The horizontal thrusters turn about Z. The smaller lift
		// fans turn about Y. Each pair counter-rotates.
		float side=sign(VERTEX.x);
		if(coating==5){
			vec2 hinge=vec2(.78*side,.15)*5.05;
			mat2 run=pitch(side*(wind*9.41+angle));
			VERTEX.xy=hinge+run*(VERTEX.xy-hinge);
			NORMAL.xy=run*NORMAL.xy;
			TANGENT.xy=run*TANGENT.xy;
			BINORMAL.xy=run*BINORMAL.xy;
		}else if(coating==6){
			vec2 hinge=vec2(.98*side,.35)*5.05;
			mat2 run=pitch(side*(wind*6.71-angle));
			VERTEX.xz=hinge+run*(VERTEX.xz-hinge);
			NORMAL.xz=run*NORMAL.xz;
			TANGENT.xz=run*TANGENT.xz;
			BINORMAL.xz=run*BINORMAL.xz;
		}
		mat2 roll=pitch(.051*sin(.9*angle));
		VERTEX.xy=roll*VERTEX.xy;
		NORMAL.xy=roll*NORMAL.xy;
		TANGENT.xy=roll*TANGENT.xy;
		BINORMAL.xy=roll*BINORMAL.xy;
		VERTEX+=vec3(cos(angle)*1.31,sin(1.38*angle)*1.54,sin(angle)*3.76);
	}else if(species==28){
		mat2 roll=pitch(.074*sin(.51*angle));
		VERTEX.xy=roll*VERTEX.xy;
		NORMAL.xy=roll*NORMAL.xy;
		TANGENT.xy=roll*TANGENT.xy;
		BINORMAL.xy=roll*BINORMAL.xy;
		VERTEX+=vec3(cos(angle)*1.62,sin(angle)*1.21,cos(.73*angle)*2.56);
	}else{
		mat2 roll=pitch(.113*cos(angle));
		VERTEX.xy=roll*VERTEX.xy;
		NORMAL.xy=roll*NORMAL.xy;
		TANGENT.xy=roll*TANGENT.xy;
		BINORMAL.xy=roll*BINORMAL.xy;
		VERTEX+=vec3(cos(angle)*3.1,sin(1.27*angle)*1.67,sin(angle)*10.68);
	}
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	if(skip_form(FRAGCOORD.xy,form_mask))discard;
	vec3 base=COLOR.rgb;
	vec3 arm=vec3(1.,finish);
	vec3 rgb=vec3(1.);
	vec3 relief=vec3(.5,.5,1.);
	if(coating==1){
		rgb=texture(pigment_cells,UV).rgb;
		arm=texture(gloss_cells,UV).rgb;
		relief=texture(relief_map_cells,UV).rgb;
	}else if(coating==0 || coating==5 || coating==6){
		if(atlas<.25) {
			rgb=texture(pigment,UV).rgb;
			arm=texture(gloss,UV).rgb;
			relief=texture(relief_map,UV).rgb;
		}else if(atlas<.75) {
			rgb=texture(pigment_1,UV).rgb;
			arm=texture(gloss_1,UV).rgb;
			relief=texture(relief_map_1,UV).rgb;
		}else {
			rgb=texture(pigment_2,UV).rgb;
			arm=texture(gloss_2,UV).rgb;
			relief=texture(relief_map_2,UV).rgb;
		}
		arm.gb*=finish;
	}
	vec3 glow=vec3(0.);
	base*=rgb;
	float glossiness=.29;
	if(coating==1){
		base=base*vec3(1.03,1.71,2.4)+vec3(.004,.012,.044);
		float edge=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),4.);
		glow=base*vec3(.21,.56,.64)+edge*vec3(.021,.071,.104);
		glossiness=.69;
	}else if(coating==7){
		// Blue afterglow on the inner nozzle wall, leaving its rim dark.
		float heat=.86+.102*sin(6.7*wind+phase*21.)+.037*sin(15.1*wind+phase);
		glow=vec3(.018,.58,1.98)*heat;
	}else if(coating==3){
		glow=base*(species==27?1.68:3.64);
	}else if(coating==4){
		float edge=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),3.);
		float sky=clamp((INV_VIEW_MATRIX*vec4(reflect(-VIEW,NORMAL),0.)).y*.53+.51,0.,1.);
		base=mix(vec3(.002,.021,.063),vec3(.017,.168,.283),sky);
		arm.gb=vec2(.137,.47);
		glossiness=.89;
		float sheen=1.-smoothstep(.0,.11,abs(sky-.71));
		glow=vec3(.019,.347,.67)*(.24*sky+.59*edge)+vec3(.12,.21,.23)*sheen*sheen;
	}else if(species==27){
		// Bring the painted yellow into the blue light of the old docks.
		base*=vec3(1.09,1.07,1.18);
	}else if(species==30){
		// The launch retains the painted stripe in the original gelcoat.
		float stripe=smoothstep(.011,.091,base.b-base.r);
		base=mix(base,base*vec3(.46,1.45,1.91)+vec3(.002,.047,.12),stripe*.87);
		glossiness=.78;
	}else if(species==28){
		base=mix(base,base*vec3(.71,.91,1.36),.4);
	}
	if(species==27){
		float rays=water_rays(world_p,wind);
		base*=.94+.34*rays;
		glow+=base*vec3(.11,.18,.24)*(.62+1.4*rays);
	}
	ALBEDO=base*mix(.65,1.,arm.r);
	EMISSION=glow;
	AO=arm.r;
	NORMAL_MAP=relief;
	NORMAL_MAP_DEPTH=.79;
	METALLIC=arm.b*.85;
	ROUGHNESS=clamp(arm.g*.87,.125,.86);
	CLEARCOAT=glossiness;
	CLEARCOAT_ROUGHNESS=.23;
}
