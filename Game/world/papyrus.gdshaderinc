// The CC0 papyrus atlas supplies the enamelled leaves and bands. Its
// normal map is flat over more than 99% of the atlas. Use the same
// sandstone grain and soft block relief as the adjacent temples.
uniform sampler2D enamel : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D patina : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform vec4 cast_tile;
uniform sampler2D cast_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cast_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D cast_arm : hint_default_white, filter_linear_mipmap, repeat_enable;
#ifdef NEAR_BOOM
#include "sightline.gdshaderinc"
#endif
varying vec3 stone;
varying vec3 world_n;
varying float height;
varying flat float phase;

#include "form_mix.gdshaderinc"

void vertex() {
	form_mask=form_coverage(VERTEX_ID,MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	mat3 m=mat3(MODEL_MATRIX);
	vec3 span=vec3(dot(m[0],m[0]),dot(m[1],m[1]),dot(m[2],m[2]));
	phase=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(.73,.58)))*193.);
	height=VERTEX.y;
	stone=(m*VERTEX)*cast_tile.x+vec3(phase,.029,1.-phase);
	world_n=normalize(m*(NORMAL/max(span,vec3(.00001))));
}

void fragment() {
	if(skip_form(FRAGCOORD.xy,form_mask))discard;
#ifdef NEAR_BOOM
	if(!IN_SHADOW_PASS && blocks_car(VERTEX,CAMERA_POSITION_WORLD,FRAGCOORD.xy,false))discard;
#endif
	vec3 glaze=texture(enamel,UV).rgb;
	vec3 wear=texture(patina,UV).rgb;
	if(UV.x>1.25){
		glaze=vec3(.454,.291,.163);
		wear=vec3(1.,.844,0.);
	}
	vec3 n=normalize(world_n);
	vec3 weight=n*n;
	weight*=weight;
	weight/=max(.001,dot(weight,vec3(1.)));
	vec2 x=vec2(stone.z,-stone.y);
	vec2 z=vec2(stone.x,-stone.y);
	vec2 y=stone.xz;
	vec3 chips=texture(cast_albedo,x).rgb*weight.x+texture(cast_albedo,y).rgb*weight.y+texture(cast_albedo,z).rgb*weight.z;
	vec3 arm=texture(cast_arm,x).rgb*weight.x+texture(cast_arm,y).rgb*weight.y+texture(cast_arm,z).rgb*weight.z;
	vec2 east=(texture(cast_normal,x).rg*2.-1.)*weight.x;
	vec2 top=(texture(cast_normal,y).rg*2.-1.)*weight.y;
	vec2 north=(texture(cast_normal,z).rg*2.-1.)*weight.z;
	vec3 grad=vec3(north.x+top.x,east.y+north.y,east.x-top.y);
	float close=1.-smoothstep(81.,262.,length(VERTEX));
	float blue=smoothstep(.03,.143,glaze.b-glaze.g);
	float gold=smoothstep(.045,.191,wear.b);
	float green=(1.-blue)*smoothstep(.028,.121,glaze.g-glaze.r);
	float red=(1.-gold)*smoothstep(.201,.337,glaze.r-glaze.g);
	float sand=1.-max(max(red,green),max(gold,blue));
	float grain=clamp(dot(chips,vec3(.213,.715,.072))*cast_tile.y-1.,-.76,.71);
	// The supporting stone is more matte and porous than the glazed
	// centre of each leaf. Match the blue and gold on the temple walls.
	vec3 tint=mix(vec3(.941,.852,.716),vec3(1.05,1.,.959),phase);
	glaze=mix(glaze,glaze*vec3(.106,.285,.872),blue);
	glaze=mix(glaze,glaze*vec3(.158,1.017,2.896),green);
	glaze=mix(glaze,glaze*vec3(1.32,.587,.245),red);
	glaze=mix(glaze,glaze*vec3(1.38,1.23,.663),gold);
	glaze*=1.-.23*sand;
	float open=smoothstep(-.37,2.44,height);
	float bleach=.78+.22*open;
	ALBEDO=glaze*tint*bleach*(.69+.31*arm.r)*(1.+(.31+.48*sand+.21*close)*grain);
	NORMAL=normalize((VIEW_MATRIX*vec4(n+grad*cast_tile.z*(.21+.71*close)*(.33+.67*sand),0.)).xyz);
	ROUGHNESS=clamp(.51*wear.g+.179*arm.g+.294*sand-.1*gold,.25,.914);
	METALLIC=.57*gold;
	EMISSION=glaze*(.068*gold+.021*green+.026*blue);
	SPECULAR=.269+.148*(1.-sand);
	AO=arm.r*wear.r*(.82+.18*open);
}
