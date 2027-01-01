// The clip is sampled once per vertex in model space. Instancing gives
// each animal an independent phase without one skeleton per shoal member.
// Secondary coordinates hold a texel column and a row of animation frames.
uniform sampler2D motion_sheet : repeat_disable,filter_linear;
uniform float frame_count;
uniform float period;
uniform float wind = 0.;
uniform int species = 0;
uniform sampler2D pigment : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D pigment_1 : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D pigment_2 : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D relief_map : hint_normal,filter_linear_mipmap,repeat_disable;
uniform sampler2D relief_map_1 : hint_normal,filter_linear_mipmap,repeat_disable;
uniform sampler2D gloss : hint_default_white,filter_linear_mipmap,repeat_disable;
uniform sampler2D gloss_1 : hint_default_white,filter_linear_mipmap,repeat_disable;
uniform sampler2D gloss_2 : hint_default_white,filter_linear_mipmap,repeat_disable;
varying flat float phase;
varying flat float chart;
varying float line;
varying float beat;
varying vec3 world_p;
#include "underlight.gdshaderinc"
#include "sightline.gdshaderinc"

#include "form_mix.gdshaderinc"

void vertex(){
	form_mask=form_coverage(VERTEX_ID,MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	// Stable in object space while the parent keeps swimming. Hashing
	// the moving world position changes both skin and pose every frame.
	phase=fract(.271*float(species)+.367*float(INSTANCE_ID)+.175);
	chart=COLOR.a;
	float rate=species==1?.74+.39*phase:(species==3?.591:(species==20?.68:.794));
	float cycle=fract(phase+wind*rate/period);
	vec2 pixel=floor(UV2+.5);
	pixel.y=pixel.y*(frame_count+1.)+cycle*frame_count;
	vec2 address=(pixel+.5)/vec2(textureSize(motion_sheet,0));
	VERTEX=textureLod(motion_sheet,address,0.).xyz;
	vec3 n=normalize(textureLod(motion_sheet,address+vec2(0.,.5),0.).xyz);
	// Transport the tangent basis to the animated surface. Rebuilding
	// tangent from screen derivatives costs detail along the folded fins.
	float sign_t=sign(dot(cross(NORMAL,TANGENT),BINORMAL));
	vec3 axis=cross(NORMAL,n);
	vec3 rot=TANGENT+cross(axis,TANGENT)+cross(axis,cross(axis,TANGENT))/max(.05,1.+dot(n,NORMAL));
	TANGENT=normalize(rot-n*dot(n,rot));
	BINORMAL=cross(n,TANGENT)*sign_t;
	NORMAL=n;
	line=VERTEX.y;
	float t=wind*.51+phase*6.283185;
	beat=sin(cycle*6.283185);
#ifdef BELL
	t*=.358;
	VERTEX+=vec3(.39*cos(t*.81),1.24*sin(t)+.18*beat,.49*sin(t*.71));
#else
	// The larger swimmers bank along their full route. Ripples and
	// small individual course corrections are local to the moving body.
	float turn=sin(.873*t)*(species==1?.113:.018);
	mat2 bank=mat2(vec2(cos(turn),sin(turn)),vec2(-sin(turn),cos(turn)));
	VERTEX.xz=bank*VERTEX.xz;
	NORMAL.xz=bank*NORMAL.xz;
	TANGENT.xz=bank*TANGENT.xz;
	BINORMAL.xz=bank*BINORMAL.xz;
	vec3 drift=vec3(.31*cos(t*.74),.33*sin(t),.58*sin(t*.71));
	VERTEX+=drift*(species==1?1.:.235);
#endif
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	if(skip_form(FRAGCOORD.xy,form_mask))discard;
	if(blocks_car(VERTEX,CAMERA_POSITION_WORLD,FRAGCOORD.xy,false))discard;
	vec4 swatch;
	vec3 surface;
	vec3 relief=vec3(.5,.5,1.);
	if(chart<.25) {
		swatch=texture(pigment,UV);
		relief=texture(relief_map,UV).rgb;
		surface=texture(gloss,UV).rgb;
	}else if(chart<.75){
		swatch=texture(pigment_1,UV);
		relief=texture(relief_map_1,UV).rgb;
		surface=texture(gloss_1,UV).rgb;
	}else{
		swatch=texture(pigment_2,UV);
		surface=texture(gloss_2,UV).rgb;
	}
	vec3 tone=swatch.rgb;
	float edge=1.-abs(dot(NORMAL,VIEW));
	float rim=edge*edge;
	float rays=water_rays(world_p,wind);
	float facing_up=clamp((INV_VIEW_MATRIX*vec4(NORMAL,0.)).y,-1.,1.);
	NORMAL_MAP=relief;
#ifdef BELL
	// Translucent moon jelly. Soft tissue, its radial markings and
	// thinner trailing arms respond differently to the luminous rim.
	float marking=smoothstep(.03,.38,tone.b-tone.g);
	float tip=smoothstep(.92,5.51,-line);
	float core=smoothstep(-1.28,.53,line);
	vec3 indigo=vec3(.237,.034,.51);
	vec3 violet=mix(vec3(.64,.067,.75),vec3(.92,.051,.38),phase);
	vec3 filament=mix(vec3(.137,.87,1.),vec3(.94,.41,.162),smoothstep(.31,.82,phase));
	vec3 dye=mix(mix(indigo,violet,.42+.54*core),filament,tip);
	dye=mix(dye,vec3(1.,.51,.825),.64*marking);
	float glow=.347+.41*rim+.32*tip+.42*marking+.054*beat+.187*rays*core;
	ALBEDO=dye*(.58+tone*.45);
	EMISSION=dye*glow*(.7+tone.b*.62)+vec3(.098,.061,.215)*rim;
	ROUGHNESS=.21+.23*surface.g;
	SPECULAR=.48;
	NORMAL_MAP_DEPTH=.41;
	ALPHA=clamp(swatch.a*(1.08+.31*rim+.26*tip+.15*core),.0,.925);
#else
	vec3 base=tone;
	if(species==2){
		float value=dot(tone,vec3(.31,.55,.14));
		vec3 back=vec3(.019,.065,.201)+vec3(.074,.21,.33)*value;
		base=mix(back,vec3(.17,.18,.184)+tone*.89,smoothstep(.21,.57,value));
		base+=rim*vec3(.012,.148,.215);
	}else if(species==20){
		// Preserve the scutes, amber rays and light edges of each scale.
		float shell=smoothstep(-.83,1.43,line);
		float scute=smoothstep(.04,.31,tone.r-.57*tone.b);
		base=mix(tone*vec3(1.13,1.28,1.26),tone*vec3(1.82,1.55,1.07),shell);
		base+=shell*scute*vec3(.216,.086,.013)+rim*vec3(.058,.17,.117);
		base*=vec3(1.284,1.14,1.012);
	}else{
		float yellow=smoothstep(.04,.28,tone.r-tone.b);
		float blue=smoothstep(.015,.11,tone.b-tone.r);
		vec3 copper=tone*vec3(1.19,.47,.47);
		vec3 silver=tone.r*vec3(.41,.938,1.13)+tone.g*vec3(.173,.193,.24);
		float golden=smoothstep(.423,.788,phase);
		copper=mix(copper,tone*vec3(1.27,1.19,.96),golden);
		float glow=smoothstep(.07,.38,phase);
		base=mix(base,mix(silver,copper,glow),yellow);
		base=mix(base,tone*vec3(.73,1.25,1.76),blue);
		base+=rim*vec3(.059,.174,.246);
	}
	// Retain the painted stripe, illuminate the belly with the blue
	// bounce from the pool and let the dorsal fins catch moving light.
	float crescent=smoothstep(-.79,.673,facing_up);
	float side=1.-abs(facing_up);
	vec3 sky=mix(vec3(.397,.614,.864),vec3(1.19,1.08,.96),crescent);
	float caustic=rays*(.19+.81*crescent);
	base*=sky*(.758+.242*surface.r);
	ALBEDO=base;
	EMISSION=base*((species==2?.106:.194)+caustic*vec3(.324,.562,.719))+rim*vec3(.013,.072,.126);
	if(species==20)EMISSION+=base*vec3(.421,.334,.115)+rim*vec3(.057,.111,.072);
	ROUGHNESS=.206+.392*surface.g-.072*caustic;
	METALLIC=.061+.127*surface.b+.067*side;
	NORMAL_MAP_DEPTH=species==20?.911:.772;
	CLEARCOAT=species==20?.151:.34;
	CLEARCOAT_ROUGHNESS=.25;
#endif
}
