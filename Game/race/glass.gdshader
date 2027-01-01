shader_type spatial;
#include "diecast.gdshaderinc"
render_mode depth_prepass_alpha, cull_back;
uniform vec4 tint : source_color;
uniform bool prototype = false;
uniform bool tuner = false;
uniform sampler2D dune : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D wrap : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
varying vec3 p;
varying float crown;
void vertex(){p = VERTEX; crown = NORMAL.y;}

void fragment(){
	vec3 n = normalize(NORMAL);
	float grazing = 1.-abs(dot(n,VIEW));
	float f = pow(max(.0,grazing),2.3);
	vec3 world = normalize((INV_VIEW_MATRIX*vec4(reflect(-VIEW,n),.0)).xyz);
	// A soft horizon and a fine embedded heating element in the rear glass.
	float sky = smoothstep(-.32,.42,world.y);
	float line = exp(-abs(world.y+.085)*18.);
	float mist = smoothstep(.72,1.,sky)*(1.-f);
	float fine = 1.-smoothstep(.004,.027,fwidth(p.y));
	float wire = (1.-smoothstep(.012,.036,abs(fract(p.y*18.)-.5)))*fine*smoothstep(.15,.55,p.z);
	// Glazing has the deepest colour low down at the rubber gasket.
	// Carry the individual glass density through to the cockpit view.
	float rim = smoothstep(.026,.912,crown);
	vec3 pane = mix(tint.rgb*(.218+.391*rim),vec3(.015,.021,.036),smoothstep(.73,1.06,abs(p.x)));
	ALBEDO = mix(pane,vec3(.31,.225,.147),wire*.42);
	METALLIC = .26;
	ROUGHNESS = .123+wire*.095;
	SPECULAR = .482;
	CLEARCOAT = .71;
	CLEARCOAT_ROUGHNESS = .122;
	EMISSION = vec3(.159,.216,.329)*(line*.44+f*.23+mist*.134)+pane*.041;
	ALPHA = clamp(.106+tint.a*.667+grazing*.259+wire*.053,.54,.976);
	// The two printed blade panels continue down the rear glass of
	// Prototype 12. They have their own opacity, specular and tint.
	if(prototype){
		vec4 decal=texture(wrap,.5+p.xz/vec2(2.56,5.6));
		float stripe=abs(p.x)+.013*p.z;
		float mask=decal.a*smoothstep(.35,.449,p.z)*(1.-smoothstep(1.39,1.52,p.z));
		mask*=smoothstep(.0,.036,stripe-.021*p.z)*(1.-smoothstep(.523,.559,stripe));
		ALBEDO=mix(ALBEDO,vec3(.006,.026,.067)+decal.rgb*vec3(.72,.93,1.25),mask);
		EMISSION+=vec3(.007,.023,.051)*mask;
		ALPHA=mix(ALPHA,.998,mask);
	}
	if(tuner && crown>.24 && p.z>.78){
		vec2 repeat_uv=vec2(p.x,p.z-1.173)/vec2(.823,.48);
		vec4 decal=texture(dune,.5+repeat_uv);
		float ink=decal.a*(1.-smoothstep(.481,.5,max(abs(repeat_uv.x),abs(repeat_uv.y))));
		ALBEDO=mix(ALBEDO,decal.rgb*.854+vec3(.091,.080,.054),ink);
		ROUGHNESS=mix(ROUGHNESS,.38,ink);
		ALPHA=mix(ALPHA,.998,ink);
	}
	float access = smoothstep(.03,1.,COLOR.r);
	AO = mix(.54,1.,access);
	AO_LIGHT_AFFECT = .17;
	if(light_pair.x>=0.) {
		vec3 incoming=reflection(world,ROUGHNESS,length(VERTEX));
		vec3 dielectric=mix(vec3(.89,.936,1.05),vec3(1.,1.05,1.11),f);
		RADIANCE=vec4(incoming*dielectric*2.08,.936);
		EMISSION=EMISSION*.32+incoming*dielectric*(.106+.142*f)*(.53+.47*access);
	}
}
