// Colour carries authored ambient occlusion and twig tint. The two
// remaining UV channels hold stiffness and phase rather than texture scale.
uniform sampler2D pigment : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
#if defined(NEEDLES) || defined(FROST)
uniform sampler2D relief_map : filter_linear_mipmap_anisotropic;
#else
uniform sampler2D relief_map : hint_normal,filter_linear_mipmap,repeat_enable;
#endif
uniform int species = 0;
uniform float wind = 0.;
uniform float sway = .14;
uniform vec3 tint = vec3(1.);
uniform float height = 20.;
varying flat float phase;
varying float high;
varying flat float chart;
#if defined(CORAL) || defined(BERRY)
uniform sampler2D pigment_1 : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D pigment_2 : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D relief_map_1 : hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D relief_map_2 : hint_normal,filter_linear_mipmap,repeat_enable;
#endif
#ifdef AGAVE
uniform sampler2D pigment_spines : source_color,filter_linear_mipmap,repeat_enable;
#endif
#if defined(CORAL) || defined(AGAVE) || defined(ASPLENIUM)
uniform sampler2D gloss : hint_default_white,filter_linear_mipmap;
uniform sampler2D gloss_1 : hint_default_white,filter_linear_mipmap;
uniform sampler2D gloss_2 : hint_default_white,filter_linear_mipmap;
#endif
#include "sightline.gdshaderinc"
#include "hover.gdshaderinc"

#ifdef SUN_GARDEN
#include "island_levels.gdshaderinc"
#else
#include "form_mix.gdshaderinc"
#endif

void vertex(){
#ifdef SUN_GARDEN
	garden_mask=garden_levels(MAIN_CAM_INV_VIEW_MATRIX[3].xyz,VERTEX_ID);
#else
	form_mask=form_coverage(VERTEX_ID,MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
#endif
	phase=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(.073,.321)))*391.);
	high=clamp(VERTEX.y/height,0.,1.);
	chart=COLOR.a;
#ifndef CORAL
	if(species==17 || species==18){
		vec3 offset=chassis_motion(chassis_seed(INSTANCE_CUSTOM.xy),wind);
		VERTEX+=vec3(cos(INSTANCE_CUSTOM.w)*offset.x,offset.y,sin(INSTANCE_CUSTOM.w)*offset.x)*INSTANCE_CUSTOM.z;
	}
	float wave=wind*(.923+.361*phase)+phase*21.+UV2.y*6.283185;
	float gust=sin(wave)+.37*sin(wave*.79+VERTEX.z*.15);
	float flutter=COLOR.a;
#ifdef BERRY
	flutter=UV2.x;
#endif
	float twist=sin(wave*5.2+VERTEX.x*.43+VERTEX.z*.37);
	float motion=sway;
#ifdef ASPLENIUM
	// The underside of this rosette rests directly against the rock.
	motion*=smoothstep(1.59,4.76,VERTEX.y);
#endif
	float flex=UV2.x;
	if(species==6){
		// Wood, needle fans and their powder use one displacement field.
		// Close points follow the same gust even across material seams.
		float bend=high*(.55+.45*high);
		float flow=wind*(.923+.361*phase)+phase*21.+high*.41;
		float arm=min(.84,length(VERTEX.xz)*.15);
		float pulse=flow*1.527+dot(VERTEX.xz,vec2(.235,.237));
		float root=flow-high*.41;
		VERTEX.y+=sway*.04*(VERTEX.z*sin(root*.83)+VERTEX.x*cos(root*.912));
		VERTEX.xz+=sway*(bend*vec2(.63*sin(flow),.37*cos(flow*.731))+
			arm*vec2(.43*sin(pulse),.28*cos(pulse)));
		flex=0.;
		flutter=0.;
	}else if(species==0 || species==1){
		// Adjacent stem sections share a continuous displacement field,
		// including the new twig joints and the original CC0 branches.
		float flow=wind*(.879+.347*phase)+phase*21.+high*.853;
		float weight=smoothstep(.04,1.,high);
		VERTEX.xz+=sway*(.61*weight)*vec2(sin(flow),.51*cos(.813*flow));
		flex=0.;
#ifdef NEEDLES
		flex=UV2.x*.37;
		flutter*=.72;
#endif
	}
	VERTEX.xz+=motion*flex*vec2(gust,.53*cos(wave*.831));
#ifdef FOLIAGE
	VERTEX.y+=flutter*motion*.16*twist;
#endif
#endif
}

void fragment(){
#ifdef SUN_GARDEN
	float px=garden_pixel(FRAGCOORD.xy);
	if(px<garden_mask.x || px>=garden_mask.y)discard;
#else
	if(skip_form(FRAGCOORD.xy,form_mask))discard;
#endif
	vec4 leaf=texture(pigment,UV);
#if defined(CORAL) || defined(BERRY)
	if(chart>.75)leaf=texture(pigment_2,UV);
	else if(chart>.25)leaf=texture(pigment_1,UV);
#endif
#ifdef AGAVE
	bool teeth=chart>.06 && chart<.19;
	if(teeth)leaf=texture(pigment_spines,UV);
#endif
#if defined(FOLIAGE) || defined(FROST)
#ifdef FROST
	ALPHA=chart>.9?1.:leaf.a;
#else
	ALPHA=leaf.a;
#endif
#ifdef ASPLENIUM
	ALPHA_SCISSOR_THRESHOLD=FERN_CUT;
#else
	ALPHA_SCISSOR_THRESHOLD=.41;
#endif
#endif
	if(!IN_SHADOW_PASS){
		if(blocks_car(VERTEX,CAMERA_POSITION_WORLD,FRAGCOORD.xy,false))discard;
		vec3 tex=texture(relief_map,UV).rgb;
#if defined(CORAL) || defined(BERRY)
		if(chart>.75)tex=texture(relief_map_2,UV).rgb;
		else if(chart>.25)tex=texture(relief_map_1,UV).rgb;
#endif
		vec3 base=leaf.rgb*tint;
		vec3 ambient=mix(vec3(.39),vec3(1.),COLOR.rgb);
		vec3 scattered=vec3(0.);
		vec3 glow=vec3(0.);
		float softness=.79;
		float rough=.79;
#ifdef CORAL
		vec3 packed=texture(gloss,UV).rgb;
		if(chart>.75)packed=texture(gloss_2,UV).rgb;
		else if(chart>.25)packed=texture(gloss_1,UV).rgb;
		vec3 dye=mix(vec3(1.33,.429,.418),vec3(.41,.938,1.67),smoothstep(.41,.63,phase));
		base=mix(base,vec3(dot(base,vec3(.32,.54,.14))),.54)*dye;
		base=mix(base,vec3(.791,.532,.332),.46*smoothstep(.72,1.,high));
		glow=base*.233;
		rough=.43+.32*packed.g;
		ambient*=.52+.48*packed.r;
#elif defined(FROST)
		// The dark rim is the transition from the underside of a cap
		// to the twigs. Keep the powder blue in shadow and warm in sun.
		vec4 stamp=texture(relief_map,UV);
		float crown=clamp(.24+.54*high+.31*COLOR.r,.0,1.);
		float ledge=smoothstep(.22,.97,stamp.b);
		float shimmer=clamp(.42+.64*crown,.45,1.04);
		vec3 winter=mix(vec3(.64,.796,1.),vec3(1.,.992,1.),crown);
		base*=winter*shimmer;
		tex=vec3(stamp.rg,1.);
		ambient*=stamp.b;
		softness=.723;
		rough=clamp(stamp.a,.48,.93);
		glow=base*vec3(.034,.051,.097)*(.22+.78*ledge);
		scattered=base*(.066+.152*(1.-ledge));
#elif defined(FOLIAGE)
		vec3 shade=mix(vec3(.82,.91,1.16),vec3(1.18,1.08,.76),phase);
		base*=shade*mix(.78,1.26,high);
		if(species==4){
			// Amber to vermilion, with warm tips above the cool valleys.
			base*=mix(vec3(1.21,.72,.56),vec3(1.04,1.43,.83),phase);
		}else if(species==6){
			// Spruce needles catch diffuse blue light reflected off the
			// snow even under the overhanging boughs.
			float tip=1.-fract(UV.y*3.);
			float rim=smoothstep(.173,.93,COLOR.r)*smoothstep(.19,.866,tip);
			base*=vec3(1.194,1.34,1.32);
			base+=mix(vec3(.016,.038,.045),vec3(.092,.202,.149),rim)*(.253+.374*high);
			glow=base*vec3(.138,.181,.227);
			ambient=mix(ambient,vec3(1.),.24);
		}else if(species==5){
			base=mix(base,base.ggr*vec3(.75,1.48,1.84),.21);
		}else if((species>=13 && species<=15)||species==18){
			// Deliberately stronger than a garden plant, like the tall
			// coloured flowers growing over the greenhouse in the race.
			float petals=smoothstep(.04,.25,leaf.r-leaf.g);
			float gold=smoothstep(.13,.41,leaf.g);
			vec3 petal_tone=species==15?vec3(.764,.291,.569):vec3(.83,.045,.089);
			vec3 fleshy=mix(petal_tone,vec3(1.,.582,.039),gold);
			base=mix(base,fleshy*(.39+.73*leaf.r),petals);
			glow=base*(.043+.132*petals);
		}
		float facing=abs(dot(NORMAL,VIEW));
		base*=.91+.13*facing;
		scattered=base*(.19+.23*high);
		softness=.54;
		rough=.56+.23*COLOR.r;
#ifdef NEEDLES
		vec4 stamp=texture(relief_map,UV);
		float crown=clamp(.65*high+.31*COLOR.r+.219*phase-.173,.0,1.);
		float blade=1.-fract(UV.y*4.);
		float fibre=smoothstep(.087,.157,leaf.g);
		float rim=clamp(.21*blade+.362*fibre+.52*crown-.097,.0,1.);
		vec3 blue=species==0?vec3(.474,.519,1.077):vec3(.467,.746,1.12);
		vec3 fresh=species==0?vec3(.874,.827,.891):vec3(1.057,.981,.862);
		vec3 albedo=mix(blue,fresh,rim);
		base*=albedo;
		base=mix(base,vec3(.073,.159,.079)*(.51+leaf.g*3.),.082);
		ambient*=.544+.416*stamp.b;
		softness=.514;
		rough=clamp(.783-.482*stamp.a,.371,.884);
		scattered=base*(.173+.223*rim);
		glow=base*(.127+.093*blade+.137*(1.-crown));
#endif
#ifdef ASPLENIUM
		vec2 scales=texture(gloss,UV).rg;
		// Each of the 16 fronds occupies its own narrow strip of the
		// native atlas. Project the relief along the actual midrib.
		float u=UV.x*16.;
		float span=(fract(u)-.5)*2.12;
		float t=clamp(1.05*(1.-UV.y),.016,.972);
		vec2 ribs_uv=anthurium_chart(span*.895,t);
		vec3 body=texture(vein,ribs_uv).rgb;
		vec2 fold=texture(vein_normal,ribs_uv).rg*vec2(2.,-2.)+vec2(-1.,1.);
		float branch=fract(floor(u)*.4379+phase*.871);
		float value=dot(body,vec3(.213,.715,.072));
		float rib=smoothstep(.062,.146,value);
		float edge=smoothstep(.65,.97,abs(span));
		float tissue=smoothstep(.018,.035,UV.y)*smoothstep(.007,.031,leaf.g);
		vec3 green=mix(vec3(.51,.884,1.74),vec3(1.62,1.09,.79),branch);
		base=mix(base,base*green, .81*tissue);
		base*=mix(1.,.674+.553*clamp(16.*value,.17,1.1),tissue);
		base+=tissue*((.016+.018*t)*vec3(.72,.99,.69)+rib*vec3(.127,.138,.027)+edge*vec3(.019,.059,.012));
		vec2 ridges=tex.xy*2.-1.+vec2(fold.y,-fold.x)*.777*tissue;
		tex=normalize(vec3(ridges,sqrt(max(.0,1.-dot(ridges,ridges)))))*.5+.5;
		ambient*=(.587+.413*scales.r)*(.684+.316*smoothstep(.04,.31,t));
		rough=.217+.427*scales.g-.058*rib;
		softness=.953;
		glow=base*(.092+.062*high+.041*edge);
		scattered=base*(.27+.23*high);
#endif
#ifdef AGAVE
		vec3 packed=texture(gloss,UV).rgb;
		if(chart>.75)packed=texture(gloss_2,UV).rgb;
		else if(chart>.25)packed=texture(gloss_1,UV).rgb;
		if(teeth){
			base=leaf.rgb*vec3(1.13,.91,.67);
			tex=vec3(.5,.5,1.);
			rough=.761;
		}else{
			base*=mix(vec3(.74,1.06,1.31),vec3(1.21,1.027,.69),phase);
			rough=.273+.452*packed.g;
			ambient*=.62+.38*packed.r;
			softness=.82;
		}
		scattered=base*.17;
#endif
#else
		base*=mix(.91,1.13,phase)*mix(.79,1.07,high);
		if(species==0 || species==1){
			vec3 trunk=texture(pigment,UV*3.679+vec2(.376,.147)).rgb;
			vec3 plate=texture(relief_map,UV*3.679+vec2(.376,.147)).rgb;
			base=base*vec3(1.71,1.26,.986)*(.891+.33*trunk.r);
			base+=vec3(.018,.012,.007)*(.49+.51*high);
			glow=base*.219;
			softness=.841;
			tex.xy=clamp(tex.xy+.253*(plate.xy-.5),vec2(.08),vec2(.92));
		}
#endif
		NORMAL_MAP=tex;
		NORMAL_MAP_DEPTH=softness;
		BACKLIGHT=scattered;
		ROUGHNESS=rough;
		SPECULAR=.26;
		ALBEDO=base*ambient;
		AO=ambient.g;
		EMISSION=glow;
	}
}
