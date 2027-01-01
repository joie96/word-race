shader_type spatial;
render_mode depth_prepass_alpha, cull_back, diffuse_lambert, fog_disabled;
#include "stone_fields.gdshaderinc"
#include "scans.gdshaderinc"
uniform float reach;
uniform sampler2D detail_albedo : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D detail_normal : hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D detail_arm : hint_default_white,filter_linear_mipmap,repeat_enable;

uniform sampler2D pigment : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D pigment_1 : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D pigment_2 : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D relief_map : hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D relief_map_1 : hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D relief_map_2 : hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D gloss : hint_default_white,filter_linear_mipmap,repeat_disable;
uniform sampler2D gloss_1 : hint_default_white,filter_linear_mipmap,repeat_disable;
uniform sampler2D gloss_2 : hint_default_white,filter_linear_mipmap,repeat_disable;
uniform sampler2D fields : repeat_enable,filter_linear_mipmap;
uniform float wind;
uniform float ceiling;
uniform bool morning;
varying vec3 world_p;
varying vec3 slope;
varying float elevation;
varying flat float chart;

void vertex() {
	chart=COLOR.a;
	// Only the skirt below the cloud bank is tightened to the flight survey.
	VERTEX.xz*=min(1.,(43.+2.15*(717.-VERTEX.y))/max(.01,length(VERTEX.xz)));
	elevation=VERTEX.y/717.;
	slope=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	// The dark foot of the model ends inside the white cloud deck.
	// Gradually uncover the sheet below it, even in a downward roll.
	float height=world_p.y-ceiling;
	vec2 coord=world_p.xz/638.+wind*vec2(.0082,.0017);
	vec2 noise=texture(fields,coord*.81).rg;
	float bank=smoothstep(.03,.94,.13+.78*noise.x+.53*noise.y-.0028*height);
	float rim=height+noise.x*94.+noise.y*57.-125.;
	float cover=smoothstep(-36.,38.,height)*smoothstep(-31.,72.,rim);
	ALPHA=cover*(1.-smoothstep(.64*reach,.926*reach,length(VERTEX)));
	float depth=1.-smoothstep(27.,153.,rim);
	float haze=max(bank*.38,depth);
	vec3 mist=mix(vec3(.26,.368,.604),morning?vec3(1.42,1.486,1.62):vec3(1.28,1.46,1.62),.55*noise.y+.46);
	vec3 pigment_sample,arm,relief;
	if(chart<.25) {
		pigment_sample=texture(pigment,UV).rgb;
		arm=texture(gloss,UV).rgb;
		relief=texture(relief_map,UV).rgb;
	}else if(chart<.75) {
		pigment_sample=texture(pigment_1,UV).rgb;
		arm=texture(gloss_1,UV).rgb;
		relief=texture(relief_map_1,UV).rgb;
	}else {
		pigment_sample=texture(pigment_2,UV).rgb;
		arm=texture(gloss_2,UV).rgb;
		relief=texture(relief_map_2,UV).rgb;
	}
	vec3 mass=stone_space(fields,world_p);
	vec2 uv=vec2(dot(mass.xz,vec2(.621,.744)),mass.y*.66)/50.;
	vec3 rock;
	vec3 stone;
	vec2 tilt;
	scan_plane(detail_albedo,detail_arm,detail_normal,uv,dFdx(uv),dFdy(uv),true,rock,stone,tilt);
	vec3 cut=vec3(.5+.5*tilt,1.);
	float base=dot(pigment_sample,vec3(.3,.61,.09));
	float ledge=.81*max(.0,slope.y)+rock.r*.6+base*.32+.158*(cut.y-.5);
	float ridge=smoothstep(.36,.86,elevation);
	float snow=smoothstep(.52,.72,ledge+.41*ridge-.38*(1.-ridge));
	vec3 rock_colour=mix(vec3(.013,.035,.092),vec3(.328,.444,.55),clamp(.24*base+rock.r*2.7,.0,1.));
	vec3 ice=mix(vec3(.218,.369,.596),vec3(.92,.954,1.13),smoothstep(.085,.91,base+ledge*.37));
	vec3 base_lit=mix(rock_colour,ice,snow);
	float air=smoothstep(302.,1590.,length(VERTEX));
	float horizon=smoothstep(1360.,2380.,length(VERTEX));
	haze=max(haze,.49*air+.51*horizon);
	ALBEDO=base_lit*(1.-haze*.94);
	EMISSION=mist*haze*.54+vec3(.016,.039,.084)*(1.-haze)+ice*snow*.076;
	AO=mix(arm.r*stone.r,1.,haze);
	ROUGHNESS=mix(max(.67,arm.g),.92,haze);
	SPECULAR=.19;
	NORMAL_MAP=mix(relief,cut,.29);
	NORMAL_MAP_DEPTH=.8*(1.-haze);
}
