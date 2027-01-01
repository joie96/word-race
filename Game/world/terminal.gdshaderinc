// The second UV set unwraps each drum, including the last segment.
// Its first coordinate counts whole panels around the circumference.
uniform int sector;
uniform float wind;
uniform vec4 cast_tile;
uniform sampler2D cast_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D cast_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D cast_arm : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform sampler2D vent : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D vent_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D vent_roughness : repeat_enable, filter_linear_mipmap;
#include "underlight.gdshaderinc"
#ifdef NEAR_BOOM
#include "sightline.gdshaderinc"
#endif
varying flat int surface;
varying flat float phase;
varying vec3 location;
varying vec3 part;
varying vec3 circumference;

#include "form_mix.gdshaderinc"

void vertex(){
	form_mask=form_coverage(VERTEX_ID,MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	surface=int(floor(UV.x));
	phase=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(.73,.58)))*193.);
	location=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	part=VERTEX;
	circumference=(MODELVIEW_MATRIX*vec4(-VERTEX.z,0.,VERTEX.x,0.)).xyz;
}

void fragment(){
	if(skip_form(FRAGCOORD.xy,form_mask))discard;
#ifdef NEAR_BOOM
	if(blocks_car(VERTEX,CAMERA_POSITION_WORLD,FRAGCOORD.xy,false)) discard;
#endif
	bool dive=sector==7 || sector==12;
	bool sky=sector==1 || sector==3;
	vec3 accent=dive?vec3(.012,.566,.82):(sky?vec3(.008,.286,.97):vec3(.023,.87,.806));
	vec3 glaze=vec3(.687,.77,.814);
	vec3 lit=vec3(0.);
	vec3 n=normalize(NORMAL);
	float metal=.5;
	float grit=.283;
	float coat=.18;
	float occlusion=1.;
	float fade=1.-smoothstep(135.,348.,length(VERTEX));
	float curve=length(part.xz);
	float facing=clamp(abs(dot(n,VIEW)),0.,1.);
	int i=surface;
	if(i==18){
		// Tint and light are stable per window. Blend away small dividers
		// as soon as multiple windows fit inside one pixel.
		float floor_id=floor((part.y+50.)/14.);
		float room=fract(sin(floor(UV2.x)*57.617+phase*237.234+floor_id*1.717)*2251.);
		float sharpness=1.-smoothstep(.085,.62,fwidth(UV2.x));
		vec2 edge=abs(fract(UV2)-.5);
		vec2 trim=1.-smoothstep(vec2(.428,.344),vec2(.476,.458),edge);
		float pane=mix(.75,trim.x*trim.y,sharpness);
		float lamp=mix(.56,smoothstep(.04,.77,room),sharpness);
		vec3 glass=mix(vec3(.016,.038,.071),vec3(.031,.153,.187),lamp);
		glaze=mix(vec3(.056,.076,.113),glass,pane);
		glaze+=vec3(.083,.142,.186)*pow(1.-facing,3.);
		metal=.324;
		grit=.117;
		coat=.795;
		// The dark return at each end of a cabin keeps the individual
		// panes legible without a row of uniformly luminous stripes.
		vec3 cabin=mix(accent,vec3(1.,.452,.09),step(.88,room)*sharpness);
		lit+=cabin*(.047+lamp*.58)*pane;
	}else if(i==6 || i==7 || i==8){
		glaze=i==6?accent:(i==7?vec3(1.,.027,.007):vec3(1.,.292,.018));
		lit=glaze*(i==7?1.18+.41*sin(3.13*wind+phase*6.28):(dive?1.81:2.26));
		metal=.14;
		grit=.21;
	}else if(i==32){
		glaze=vec3(.033,.048,.067);
		if(fade>.0 && UV2.y>.0){
			vec2 chart=UV2+vec2(.042,.083);
			vec3 grating=texture(vent,chart).rgb;
			vec2 xy=texture(vent_normal,chart).rg*2.-1.;
			vec3 tangent=normalize(circumference);
			vec3 bitangent=normalize(cross(n,tangent));
			n=normalize(n+fade*.741*(tangent*xy.x-bitangent*xy.y));
			glaze=mix(glaze,vec3(.305,.4,.591)*grating,fade);
			grit=mix(.314,.143+.632*texture(vent_roughness,chart).r,fade);
		}
		occlusion=.73;
	}else{
		if(i==0)glaze=vec3(.071,.117,.164);
		if(i==3)glaze=vec3(.374,.481,.597);
		if(i==5)glaze=vec3(.813,.332,.026);
		if(i==27)glaze=sky?vec3(.933,.408,.022):vec3(.017,.218,.348);
		if(i==22){
			glaze=sky?vec3(.873,.812,.697):(dive?vec3(.536,.69,.767):vec3(.713,.771,.796));
			metal=.29;
			coat=.49;
			// Radial joints remain aligned where the curved segments meet.
			// Use a footprint-aware transition instead of shrinking the grooves
			// into alternating bright and dark pixels in a distant view.
			float panel=UV2.x*24.;
			float u=abs(fract(panel+.5)-.5);
			float slope=max(fwidth(panel),.0001);
			float relief=1.-smoothstep(.085,.45,slope);
			float seam=1.-smoothstep(.004,.012+slope*.5,u);
			float blade=1.-smoothstep(.002,.009+slope*.5,abs(u-.029));
			float alloy=fract(sin(floor(panel)*42.64+phase*794.327)*1358.);
			glaze*=1.+relief*(.073*(alloy-.5)-.411*seam+.088*blade);
			occlusion*=1.-relief*.18*seam;
			grit+=relief*(.137*seam+.049*alloy);
		}
		// Use a clean painted finish on the large shells. Each service
		// strip has a real bevel, seams are subordinate to that contour.
		if(fade>.0){
			vec2 chart=part.xz;
			bool around=curve>.001 && UV2.y>.0;
			if(around) chart=vec2(57.2*UV2.x,part.y+.38*curve);
			chart=chart*cast_tile.x+vec2(phase,.422);
			vec3 steel=texture(cast_albedo,chart).rgb;
			vec3 arm=texture(cast_arm,chart).rgb;
			vec2 xy=texture(cast_normal,chart).rg*2.-1.;
			vec3 tangent=around?normalize(circumference):vec3(1.,0.,0.);
			vec3 bitangent=cross(n,tangent);
			n=normalize(n+fade*.477*(cross(bitangent,n)*xy.x-bitangent*xy.y));
			float b=dot(steel,vec3(.2126,.7152,.0722))*cast_tile.y;
			glaze*=1.+fade*clamp(.142*(b-1.),-.196,.198);
			grit+=fade*.231*(arm.g-.41);
			occlusion*=1.+.54*fade*(arm.r-1.);
		}
	}
	if(dive && location.y<(sector==7?-10.6:-27.6)){
		float facing_up=(INV_VIEW_MATRIX*vec4(n,0.)).y;
		lit+=glaze*vec3(.047,.326,.537)*water_rays(location,wind)*max(0.,facing_up+.49);
	}
	NORMAL=FRONT_FACING?n:-n;
	ALBEDO=glaze*(.938+.106*phase);
	ROUGHNESS=grit;
	METALLIC=metal;
	CLEARCOAT=coat;
	CLEARCOAT_ROUGHNESS=.328;
	EMISSION=lit;
	AO=occlusion;
}
