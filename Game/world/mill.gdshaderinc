// The race traverses this mill both on the ground and across its right
// wall. The same pigment, joints and circular charts survive all LODs.
#include "heartwood.gdshaderinc"
uniform int assembly;
uniform vec4 board_tile;
uniform sampler2D board_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D board_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D board_arm : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform vec4 steel_tile;
uniform sampler2D steel_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D steel_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D steel_arm : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform sampler2D rings : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D rings_normal : hint_normal, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D rings_roughness : repeat_disable, filter_linear_mipmap;

#ifdef NEAR_BOOM
#include "sightline.gdshaderinc"
#endif
varying flat int slot;
varying flat float phase;
varying vec3 world_p;
varying vec3 world_n;
varying vec3 part;
varying vec3 axis;

#include "form_mix.gdshaderinc"

void vertex(){
	form_mask=form_coverage(VERTEX_ID,MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	slot=int(floor(UV.x));
	phase=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(.73,.58)))*193.);
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	world_n=MODEL_NORMAL_MATRIX*NORMAL;
	part=VERTEX;
	axis=NORMAL;
}

void fragment(){
	if(skip_form(FRAGCOORD.xy,form_mask))discard;
#ifdef NEAR_BOOM
	if(blocks_car(VERTEX,CAMERA_POSITION_WORLD,FRAGCOORD.xy,false)) discard;
#endif
	int i=slot;
	float d=length(VERTEX);
	float close=1.-smoothstep(127.,374.,d);
	vec3 n=normalize(world_n);
	float sun=smoothstep(-1.6,15.,part.y);
	vec3 base=vec3(.118,.178,.227);
	vec3 lit=vec3(0.);
	float metal=0.;
	float rough=.512;
	float occlusion=1.;
	float coat=.112;
	if(assembly==1 && i==13){
		vec3 grain_n;
		heartwood(world_p,UV2,n,.94,phase,d,base,grain_n,occlusion,rough,coat);
		n=grain_n;
		base*=vec3(1.249,1.076,.956);
		lit=base*.128;
	}else if(assembly==1 && i==34){
		vec3 pigment=texture(rings,UV2).rgb;
		vec2 knot=texture(rings_normal,UV2).rg*vec2(2.,-2.)+vec2(-1.,1.);
		float polish=texture(rings_roughness,UV2).r;
		float outer=smoothstep(.306,.379,length(UV2-vec2(.481,.512)));
		base=pigment*mix(vec3(1.22,1.071,.81),vec3(.53,.293,.177),outer);
		lit=base*.217;
		rough=mix(.308,polish,.62);
		n=normalize(n+close*.69*growth_gradient(world_p,n,UV2,knot));
	}else if(assembly==0 && (i==34 || i==13)){
		vec3 board=texture(board_albedo,UV2).rgb;
		vec2 splits=texture(board_normal,UV2).rg*vec2(2.,-2.)+vec2(-1.,1.);
		vec3 material=texture(board_arm,UV2).rgb;
		float value=dot(board,vec3(.213,.715,.072))*board_tile.y;
		float gap=abs(fract(UV2.y*13.+.5)-.5);
		float w=min(.38,.51*fwidth(UV2.y)*13.);
		float end=smoothstep(.003,.051+w,gap);
		float shade=.819+.172*sun;
		vec3 honey=mix(vec3(.062,.023,.012),vec3(.477,.304,.151),smoothstep(.48,1.48,value));
		vec3 cool=mix(vec3(.027,.024,.021),vec3(.331,.311,.211),smoothstep(.51,1.57,value));
		base=mix(honey,cool,.437+.19*(1.-sun))*(.42+.59*material.r);
		base=mix(base,board,.261);
		base*=mix(.637,1.,end)*shade;
		if(i==13)base*=vec3(.623,.501,.42);
		rough=clamp(.19+.608*material.g,.38,.86);
		occlusion=mix(.433,1.,material.r)*shade;
		n=normalize(n+close*board_tile.z*growth_gradient(world_p,n,UV2,splits));
		coat=.063+.104*sun;
		lit=base*(.186-.077*sun);
	}else{
		vec3 a=abs(axis);
		vec2 plane=a.y>max(a.x,a.z)?part.xz:(a.x>a.z?part.zy:part.xy);
		vec2 uv=plane*steel_tile.x+vec2(.229,.607)*phase;
		vec3 skin=texture(steel_albedo,uv).rgb;
		vec3 finish=texture(steel_arm,uv).rgb;
		vec2 pressed=texture(steel_normal,uv).rg*vec2(2.,-2.)+vec2(-1.,1.);
		float grain=clamp(dot(skin,vec3(.213,.715,.072))*steel_tile.y,.21,1.9);
		metal=.573;
		rough=.18+.331*finish.g;
		coat=.265;
		occlusion=.61+.383*finish.r;
		if(i==1 || i==3){
			base=i==1 ? vec3(.816,.841,.861):vec3(.437,.511,.558);
			metal=.785;
			rough=.161+.152*finish.g;
		}else if(i==2){base=vec3(.029,.038,.057);}
		else if(i==4){base=vec3(.371,.121,.023);metal=.687;}
		else if(i==5){base=vec3(.971,.521,.092);metal=.761;}
		else if(i==8){base=vec3(1.,.317,.026);lit=base*1.337;metal=.07;}
		else if(i==9){base=vec3(.794,.912,.965);lit=base*2.561;metal=.071;}
		else if(i==18){
			base=vec3(.019,.148,.312);
			float strip=abs(fract(part.y*1.89+.44)-.5);
			lit=vec3(.023,.367,.692)*(.331+.301*smoothstep(.009,.17,strip));
			rough=.133;
			coat=.608;
		}else if(i==24){base=vec3(.966,.172,.021);metal=.419;}
		else if(i==27){base=vec3(.037,.331,.369);metal=.463;}
		if(assembly==3 && (i==1 || i==3)){
			float radius=length(part.xy);
			float groove=sin(radius*43.)*(1.-smoothstep(.028,.073,fwidth(radius)));
			base*=.937+.083*groove;
			rough+=.039*groove;
		}
		base*=.793+.211*grain;
		lit+=base*.103;
		n=normalize(n+.346*close*growth_gradient(world_p,n,uv,pressed));
	}
	NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz)*(FRONT_FACING?1.:-1.);
	ALBEDO=base;
	ROUGHNESS=rough;
	METALLIC=metal;
	CLEARCOAT=coat;
	CLEARCOAT_ROUGHNESS=.29;
	AO=occlusion;
	EMISSION=lit;
}
