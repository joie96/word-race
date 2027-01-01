#include "scans.gdshaderinc"
// The native LODs each have a different unwrap. Every triangle belongs
// to one chart, so neither the rock nor the cracks blend across UV seams.
uniform sampler2D pigment : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D pigment_1 : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D pigment_2 : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D relief_map : hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D relief_map_1 : hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D relief_map_2 : hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D gloss : hint_default_white,filter_linear_mipmap,repeat_disable;
uniform sampler2D gloss_1 : hint_default_white,filter_linear_mipmap,repeat_disable;
uniform sampler2D gloss_2 : hint_default_white,filter_linear_mipmap,repeat_disable;
// Secondary mineral detail has a physical scale, independent of the
// size and aspect ratio of the source placement. Reuse its course maps.
uniform vec4 detail_tile;
uniform sampler2D detail_albedo : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D detail_normal : hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D detail_arm : hint_default_white,filter_linear_mipmap,repeat_enable;
varying vec3 world_p;
varying vec3 world_n;
varying vec3 world_t;
varying vec3 world_b;
uniform vec3 tint;
uniform int species;
uniform float height;
varying flat float chart;
varying flat float phase;
varying float altitude;

#include "form_mix.gdshaderinc"

void vertex(){
	form_mask=form_coverage(VERTEX_ID,MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	chart=COLOR.a;
	phase=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(.73,.58)))*193.);
	altitude=VERTEX.y/height;
	// These models follow differently scaled local axes. Correct for
	// that stretch before Godot rotates the tangent basis to view space.
	mat3 a=mat3(MODEL_MATRIX);
	vec3 span=vec3(dot(a[0],a[0]),dot(a[1],a[1]),dot(a[2],a[2]));
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	world_n=normalize(a*(NORMAL/max(span,vec3(.000001))));
	world_t=normalize(a*TANGENT);
	world_b=normalize(a*BINORMAL);
}

#ifdef NEAR_BOOM
#include "sightline.gdshaderinc"
#endif

void fragment(){
	if(skip_form(FRAGCOORD.xy,form_mask))discard;
#ifdef NEAR_BOOM
	if(!IN_SHADOW_PASS && blocks_car(VERTEX,CAMERA_POSITION_WORLD,FRAGCOORD.xy,false))discard;
#endif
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
	float dry=smoothstep(-.062,.71,altitude);
	float cavities=smoothstep(.22,.993,arm.r);
	vec3 base=pigment_sample*tint;
	float value=dot(base,vec3(.213,.715,.072));
	bool orbit=species>=41;
	if(orbit){
		// Different regolith tones on the same three bearings. Keep the
		// brighter result below the white ceramic of the docking rings.
		float exposure=species==42 ? 2.19 : (species==43 ? 4.12 : 2.78);
		vec3 dust=mix(vec3(.739,.863,1.09),vec3(1.219,.856,.752),phase);
		base=mix(base,vec3(value),.28);
		base=clamp(base*exposure*dust+vec3(.012,.012,.018),vec3(0.),vec3(.93));
	}else if(species==25){
		// The snow cap is part of the rock's silhouette. In the exposed
		// granite carry the cool light of the local glacier.
		float pack=smoothstep(.193,.664,value);
		vec3 rock=mix(vec3(.019,.028,.072),vec3(.39,.443,.512),clamp(value*3.47,.0,1.));
		vec3 snow=mix(vec3(.396,.568,.789),vec3(.703,.837,.94),clamp(value,.0,1.));
		base=mix(mix(rock,base,.314),snow,pack);
		base*=mix(vec3(.731,.779,.884),vec3(1.039,1.047,1.),phase);
	}else if(species==26){
		// Retain the mossy tops of the cool columns, grading to the blue
		// of the adjacent shade and the red, iron-rich lower joints.
		vec3 stone=mix(vec3(.023,.026,.043),vec3(.241,.266,.327),smoothstep(.007,.231,value));
		base=mix(base,stone,.47)*mix(vec3(.83,.784,.814),vec3(1.084,1.091,1.061),dry);
		base*=mix(vec3(.92,.836,.736),vec3(1.121,1.092,1.22),phase);
	}else if(species==24) {
		// Dark granite below the painted maples. Keep the fine lichen.
		base=mix(base,vec3(value)*vec3(.72,.963,1.31),.31);
		base*=mix(vec3(.81,.914,.88),vec3(1.09,1.151,1.098),phase);
	}else{
		// Carry the amber leeward faces and red bands into the sand.
		vec3 lit=mix(vec3(.819,.58,.395),vec3(1.14,1.095,.864),dry);
		base=mix(base,value*vec3(1.482,.956,.491),.364+.209*phase);
		base*=mix(lit,vec3(1.03,1.126,1.42),phase*.619);
	}
	// Keep the ledges and dark seams of the scanned outcrop. Add finer
	// grains from the texture of the surrounding cliff in world space.
	vec3 n=normalize(world_n);
	vec3 t=normalize(world_t-dot(n,world_t)*n);
	vec3 b=normalize(world_b-dot(n,world_b)*n);
	vec2 lift=relief.rg*2.-1.;
	vec3 shaped=normalize(n*sqrt(max(.001,1.-dot(lift,lift)))+t*lift.x+b*lift.y);
	vec3 blend=n*n;
	blend*=blend;
	blend/=max(.001,dot(blend,vec3(1.)));
	vec3 p=world_p*detail_tile.x*(orbit?1.07:1.72);
	p.y=-p.y-.083*p.x+.111*p.z;
	vec3 grain;
	vec3 faces;
	vec3 gradient;
	scan_stone(detail_albedo,detail_arm,detail_normal,p,blend,grain,faces,gradient);
	gradient-=n*dot(n,gradient);
	float close=1.-smoothstep(102.,547.,length(VERTEX));
	float etched=dot(grain*detail_tile.y,vec3(.213,.715,.072))-1.;
	float seam=smoothstep(-.4,.31,etched)-.53;
	float pack=species==25?smoothstep(.193,.664,value):0.;
	float cut=mix(1.,.207,pack);
	float weathering=orbit ? .457*etched+.321*seam : .63*etched+.473*seam;
	base*=clamp(1.+weathering*(.31+.69*close)*detail_tile.w*cut,.583,1.52);
	gradient*=cut;
	float slope=orbit ? .44+.714*close : .25+.71*close;
	NORMAL=normalize((VIEW_MATRIX*vec4(shaped+gradient*detail_tile.z*slope,0.)).xyz);
	if(orbit){
		ALBEDO=base*(.399+.375*cavities+.161*faces.r);
		ROUGHNESS=clamp(.65*arm.g+.31*faces.g,.31,.89);
		AO=arm.r*faces.r;
		SPECULAR=.364;
	}else{
		ALBEDO=base*(.427+.41*cavities+.143*faces.r);
		AO=arm.r*faces.r*(.64+.36*dry);
		ROUGHNESS=clamp(.17+.49*arm.g+.31*faces.g,.49,.98);
		SPECULAR=.26;
	}
}
