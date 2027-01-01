// Painterly gradients and brightly coloured enamel on top of genuine UVs.
// The silhouettes, veins, bolts and cast-metal relief come from the model.
// No billboard geometry is used on the large tropical leaves.
uniform sampler2D pigment : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D relief_map : hint_normal,repeat_enable,filter_linear_mipmap;
uniform sampler2D weather : hint_default_white,repeat_enable,filter_linear_mipmap;
uniform sampler2D glow_map : hint_default_black,repeat_enable,filter_linear_mipmap;
uniform sampler2D fields : repeat_enable,filter_linear_mipmap;
uniform int finish = 0;
uniform int sector = 0;
uniform float wind = 0.;
uniform int motion = 0;
#ifdef LEAF
uniform sampler2D shape : hint_default_white,repeat_enable,filter_linear_mipmap;
uniform sampler2D sprays : hint_default_black,repeat_enable,filter_linear_mipmap;
#endif
varying flat float phase;
varying vec3 world_p;
varying float height;
#ifdef LEAF
varying vec3 branch;
varying float exposure;
#endif

#if defined(NEAR_BOOM) || defined(LEAF)
#include "sightline.gdshaderinc"
#endif

#include "ocean_swell.gdshaderinc"

#include "form_mix.gdshaderinc"

void vertex(){
	form_mask=form_coverage(VERTEX_ID,MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	vec3 p=MODEL_MATRIX[3].xyz;
	phase=fract(sin(dot(p.xz,vec2(.17,.61)))*171.);
	height=VERTEX.y;
	if(motion==1){
		float w=wind*(.83+.41*phase)+phase*37.13;
		float amp=smoothstep(.04,1.76,height);
		if(finish==4 || finish==5)amp=.45*smoothstep(.35,6.9,height);
		VERTEX.xz+=amp*vec2(.113*sin(w),.074*cos(.77*w));
	}else if(motion==2){
		vec4 sea=mooring(p.xz,wind);
		mat3 pose=float_pose(mat3(MODEL_MATRIX),sea.xyz);
		VERTEX=pose*VERTEX;
		VERTEX.y+=sea.w/length(MODEL_MATRIX[1].xyz);
		NORMAL=pose*NORMAL;
		TANGENT=pose*TANGENT;
		BINORMAL=pose*BINORMAL;
	}
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
#ifdef LEAF
	branch=mat3(MODEL_MATRIX)*VERTEX;
	exposure=normalize(MODEL_NORMAL_MATRIX*NORMAL).y;
#endif
}

void fragment(){
	if(skip_form(FRAGCOORD.xy,form_mask))discard;
#if defined(NEAR_BOOM) || defined(LEAF)
	if(blocks_car(VERTEX,CAMERA_POSITION_WORLD,FRAGCOORD.xy,false)) discard;
#endif
	vec3 albedo=texture(pigment,UV).rgb;
	vec3 patina=texture(weather,UV).rgb;
	float ao=patina.r;
	float luminance=dot(albedo,vec3(.2126,.7152,.0722));
	float relief=.74;
	vec3 base=albedo;
	vec3 light=vec3(0.);
	vec3 back=vec3(0.);
	float metal=patina.b;
	float rough=.24+.57*patina.g;
	float gloss=.0;
	float sun=clamp(dot(NORMAL,VIEW_MATRIX[1].xyz),-1.,1.);
#ifdef LEAF
	bool spray=finish==4 && UV.x>2.5;
	if(finish==4)sun=exposure;
	float coverage=texture(shape,UV).r;
	if(spray){
		// Distant twigs have their own projected coverage, facing and
		// reflectance. Undo the coverage weighting after mip filtering.
		vec3 pine_data=texture(sprays,UV).rgb;
		coverage=.926*pine_data.r;
		vec2 grain=clamp(pine_data.gb/max(.004,pine_data.r),vec2(.0),vec2(1.));
		sun=2.*grain.x-1.;
		luminance=.013+.091*grain.y;
		albedo=vec3(.039,.093,.062)*(.28+grain.y);
		patina=vec3(.85,.69,.0);
		ao=.87;
	}
	ALPHA=coverage;
	ALPHA_SCISSOR_THRESHOLD=.49-.192*smoothstep(18.,102.,length(VERTEX));
	ALPHA_ANTIALIASING_EDGE=.237;
	ALPHA_TEXTURE_COORDINATE=UV*vec2(textureSize(shape,0));
	bool pine=finish==4;
	bool petal=finish==2;
	// Paint in two broad green families. The yellow-orange petals retain
	// a separate coral family, so their light edges cannot turn olive.
	float cell=smoothstep(.009,pine?.129:.253,luminance);
	vec3 shade=mix(vec3(.006,.061,.092),vec3(.015,.102,.016),phase);
	vec3 edge=mix(vec3(.31,.711,.04),vec3(.061,.586,.166),phase);
	if(pine){
		shade=vec3(.008,.04,.067);
		edge=vec3(.041,.312,.271);
	}
	vec3 green=mix(shade,edge,cell)*(.76+.31*smoothstep(-.82,.81,sun));
	base=mix(green,albedo*1.28,.27);
	if(petal){
		float orange=smoothstep(-.042,.059,albedo.r-albedo.g);
		vec3 hue=mix(vec3(.923,.043,.058),vec3(1.,.565,.016),phase);
		base=mix(base,hue*(.49+.642*cell)+.35*albedo,orange);
	}
	if(pine){
		// Shade a whole spray as one rounded volume. A two-sided card
		// must never flip its snow from white to dark as the eye passes.
		float radius=length(branch.xz);
		vec3 up=normalize(vec3(branch.x,1.05+height*.12,branch.z));
		vec3 contour=mat3(VIEW_MATRIX)*up;
		NORMAL=normalize(contour+.213*NORMAL);
		float edge_light=smoothstep(.02,1.59,radius);
		float pockets=texture(fields,branch.xz*.131+vec2(.21*height,.43*height)).r;
		float coat=smoothstep(.44,1.13,.51*edge_light+.468*pockets+.24*sun+.11*cell+(spray?.052:.0));
		float tip=smoothstep(.66,1.3,edge_light+.62*(pockets-.5));
		base=mix(vec3(.004,.033,.062),vec3(.013,.142,.147),clamp(.17+.37*cell+.23*edge_light+.18*sun,.0,1.));
		if(sector==9 || sector==13){
			base=mix(base,vec3(.43,.64,.78)*(.76+.17*cell),.71*coat*coat+.082*tip);
		}
		ao=.67+.24*edge_light;
	}
	rough=.46+.226*patina.g;
	relief=pine ? (spray ? .0 : .13) : .56;
	metal=.0;
	back=base*vec3(.18,.24,.14);
	ao*=.59+.41*smoothstep(.02,pine?3.3:1.41,height);
#else
	if(finish==3){
		float plant=smoothstep(-.007,.028,albedo.g-albedo.r);
		vec3 shade=mix(vec3(.066,.075,.105),vec3(.024,.121,.046),plant);
		vec3 edge=mix(vec3(.419,.286,.149),vec3(.314,.535,.073),plant);
		float t=smoothstep(.012,.153,luminance);
		base=mix(shade,edge,t)*(.73+.52*patina.r);
		metal=.0;
		ao=.67+.33*patina.r;
		rough=.51+.36*patina.r;
	}else if(finish==5){
		// Fir bark and the snow line have distinct reflectance.
		base=mix(vec3(.033,.052,.082),vec3(.218,.157,.114),smoothstep(.007,.192,luminance));
		base=mix(base,vec3(.548,.82,.962),smoothstep(.45,.88,sun));
		metal=.0;
	}else if(finish==6){
		// Ochre, wine and peach echoes from the sunset on this world.
		base=mix(vec3(.136,.032,.019),vec3(.974,.553,.168),smoothstep(.022,.31,luminance));
		base=mix(base,albedo,.19);
		metal=.0;
	}else if(finish==7 || finish==8){
		if(finish==7)base=mix(vec3(.13,.05,.032),vec3(.721,.351,.087),smoothstep(.0,.47,luminance));
		else base=mix(vec3(.041,.08,.064),vec3(.19,.57,.235),smoothstep(.019,.37,luminance));
		metal=.0;
	}else if(finish==9){
		vec3 cold=sector==2 ? vec3(.113,.079,.35) : vec3(.038,.115,.243);
		vec3 gold=sector==2 ? vec3(.67,.331,.232) : vec3(.42,.367,.584);
		vec3 tone=mix(cold,gold,.27+.44*phase+.19*sun);
		base=tone*clamp(.17+3.72*luminance,.157,1.91);
		rough=.67+.22*patina.g;
		metal=.06;
	}else if(finish==10){
		base=mix(vec3(.176,.026,.097),vec3(.886,.62,.294),smoothstep(.032,.59,luminance));
		base+=vec3(.014,.117,.103)*smoothstep(.04,.468,sun);
		light+=vec3(.054,.16,.29)*smoothstep(.23,.93,texture(fields,world_p.xz*.031+wind*.023).g);
		gloss=.34;
		metal=.132;
	}else{
		// The paint is a function of the district, not a baked tint
		// from a photograph. Keep real welds and flanged joints intact.
		float hue=clamp((max(albedo.r,albedo.b)-albedo.g)*2.32+.51*phase,.0,1.);
		vec3 accent=vec3(.98,.347,.018);
		if(sector==2 || sector==4)accent=vec3(.234,.872,.027);
		if(sector==10 || sector==5)accent=vec3(.941,.076,.008);
		if(sector==9 || sector==13)accent=vec3(.013,.473,.953);
		vec3 enamel=mix(vec3(.035,.138,.416),accent,smoothstep(.27,.64,hue));
		vec3 steel=mix(vec3(.024,.051,.081),vec3(.69,.813,.901),smoothstep(.014,.42,luminance));
		float stripe=1.-smoothstep(.025,.19,luminance);
		base=mix(steel,enamel*(.47+clamp(5.2*luminance,.0,.82)),.68*stripe+.21);
		if(finish==11 || finish==12){
			float red=smoothstep(.031,.28,albedo.r-albedo.b);
			base=finish==11 ? mix(steel,vec3(.971,.12,.021)*(.63+.45*albedo.r),red) : mix(steel,base,.38);
			vec3 emission=texture(glow_map,UV).rgb;
			light+=emission*(finish==11?vec3(4.,1.43,.17):vec3(3.43,2.025,.658));
		}
		if(finish==13)base=mix(steel,vec3(.992,.472,.027)*(.63+1.86*luminance),smoothstep(.005,.057,albedo.r-albedo.b));
		if(finish==14)base=mix(steel,vec3(.014,.183,.764)*(.53+1.63*luminance),smoothstep(.011,.102,albedo.b-albedo.r));
		gloss=.39;
		rough=.17+.49*patina.g;
		metal=.21+.61*patina.b;
	}
#endif
	vec3 detail=texture(relief_map,UV).rgb;
	NORMAL_MAP=detail;
	NORMAL_MAP_DEPTH=relief;
	ALBEDO=base*(.71+.29*ao);
	METALLIC=metal;
	ROUGHNESS=rough;
	CLEARCOAT=gloss;
	CLEARCOAT_ROUGHNESS=.28;
	EMISSION=light;
	AO=ao;
	BACKLIGHT=back;
}
