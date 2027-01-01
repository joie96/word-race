shader_type spatial;
render_mode cull_disabled;
uniform sampler2D pigment : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D relief_map : hint_normal,filter_linear_mipmap_anisotropic;
uniform sampler2D gloss : hint_default_white,filter_linear_mipmap;
uniform int species;
uniform float wind;
uniform float height;
uniform float sway;
uniform vec3 tint;
varying flat float phase;
varying vec3 world_p;
varying float level;
#include "sightline.gdshaderinc"
#include "underlight.gdshaderinc"

#include "form_mix.gdshaderinc"

void vertex(){
	form_mask=form_coverage(VERTEX_ID,MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	phase=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(.073,.321)))*391.);
	level=clamp(VERTEX.y/height,0.,1.);
	// Both sides of a joint follow the same height field. The derivative
	// is zero at the root and crown and drives the shading basis too.
	float h=UV2.y;
	float t=wind*(.679+.236*phase)+phase*21.;
	float a=t-2.41*h;
	float b=t*.661+3.475*h;
	vec2 current=vec2(sin(a)+.342*sin(b),.52*cos(a));
	vec2 gradient=vec2(-2.41*cos(a)+1.18845*cos(b),1.2532*sin(a));
	float span=species==16?4.11:(species==9?14.97:11.16);
	vec2 slope=sway*(6.*h*(1.-h)*current+UV2.x*gradient)/span;
	VERTEX.xz+=sway*UV2.x*current;
	NORMAL.y-=dot(slope,NORMAL.xz);
	TANGENT.xz+=slope*TANGENT.y;
	BINORMAL.xz+=slope*BINORMAL.y;
	NORMAL=normalize(NORMAL);
	TANGENT=normalize(TANGENT);
	BINORMAL=normalize(BINORMAL);
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	if(skip_form(FRAGCOORD.xy,form_mask))discard;
	if(!IN_SHADOW_PASS){
		if(blocks_car(VERTEX,CAMERA_POSITION_WORLD,FRAGCOORD.xy,false))discard;
		vec3 tex=texture(pigment,UV).rgb;
		vec3 arm=texture(gloss,UV).rgb;
		float beams=species==16?0.:water_rays(world_p,wind);
		float facing=abs(dot(NORMAL,VIEW));
		float shine=1.-facing;
		float rim=shine*shine;
		vec3 body=tex*tint;
		vec3 glow;
		float tip=smoothstep(.57,.98,level);
		if(species==16){
			float plume=smoothstep(.014,.081,tex.r-tex.g+.036*level);
			vec3 golden=mix(vec3(.676,.467,.167),vec3(.836,.681,.348),phase);
			vec3 green=body*mix(vec3(.332,.462,.59),vec3(1.106,.84,.334),.42*level+.58*phase);
			body=mix(green,golden*(.057+.64*tex.r)*(.713+.287*tip),plume);
			ALBEDO=body*(.54+.52*smoothstep(.0,.56,level));
			BACKLIGHT=body*(.096+.082*plume);
			glow=body*(.067+.043*tip+.053*rim);
		}else if(species==9){
			// Amber blades over a cool, rooted stalk. Retain the CC0
			// scan's vein detail through the gradient in the water.
			float val=dot(body,vec3(.39,.5,.11));
			vec3 top=mix(vec3(1.15,1.08,.14),vec3(1.72,.65,.089),phase);
			vec3 leaf=mix(vec3(.047,.97,.775),top,smoothstep(.064,.913,level+.285*phase));
			body=mix(body,leaf*val,.878);
			ALBEDO=body*(.787+.556*beams);
			BACKLIGHT=body*(.31+.174*tip);
			glow=body*(.122+.085*beams+.247*rim);
		}else{
			// Pearly tips, darker forks, and a cool blue limestone foot.
			float net=smoothstep(.097,.257,level);
			float edge=smoothstep(.367,.772,tex.g);
			vec3 hue=mix(vec3(.632,.54,.943),vec3(1.238,.326,.634),phase);
			body=mix(tex,body*mix(hue,vec3(1.17,.837,1.07),edge*.86),net);
			body*=mix(vec3(1.),mix(vec3(.423,.417,.822),vec3(1.12,1.09,.962),smoothstep(.213,1.04,level)),net);
			ALBEDO=body*(.68+.327*beams+.149*tip);
			BACKLIGHT=body*.157*net;
			glow=body*net*(.084+.117*beams+.097*rim+.096*edge);
		}
		EMISSION=glow;
		NORMAL_MAP=texture(relief_map,UV).rgb;
		NORMAL_MAP_DEPTH=.816;
		ROUGHNESS=.257+.514*arm.g;
		SPECULAR=.304;
		AO=.716+.284*arm.r;
	}
}
