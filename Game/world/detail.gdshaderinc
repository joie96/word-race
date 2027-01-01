// Finish indices match atelier.py. Sculpted surfaces carry baked ambient
// visibility in UV.y, including narrow seams between neighbouring parts.
#include "tissue.gdshaderinc"
#include "underlight.gdshaderinc"
#include "projections.gdshaderinc"
uniform int sector;
uniform int motion;
uniform vec4 enamel : source_color = vec4(1.);
uniform float wind;
uniform sampler2D wear : repeat_enable, filter_linear_mipmap;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
uniform sampler2D leaf : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D leaf_normal : hint_normal, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D petal : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D petal_normal : hint_normal, repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec4 cast_tile = vec4(0.);
uniform sampler2D cast_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D cast_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D cast_arm : hint_default_white, repeat_enable, filter_linear_mipmap;
varying flat int slot;
varying flat float seed;
varying vec3 world_p;
varying vec3 world_n;
varying vec3 local_p;

const vec3 paint[60] = vec3[60](
	vec3(.012,.017,.041),vec3(.078,.118,.181),vec3(.498,.621,.751),vec3(.884,.872,.793),
	vec3(.022,.151,.83),vec3(.01,.417,.542),vec3(.973,.363,.016),vec3(.843,.021,.018),
	vec3(1.,.559,.081),vec3(.418,.171,.034),vec3(.006,.078,.152),vec3(.88,.986,1.),
	vec3(.016,.764,1.),vec3(1.,.371,.016),vec3(1.,.026,.007),vec3(.966,.027,.342),
	vec3(.39,.922,.031),vec3(.297,.032,.58),vec3(.75,.843,.931),vec3(.024,.024,.069),
	vec3(.375,.096,.071),vec3(.814,.491,.206),vec3(.683,.261,.093),vec3(.947,.742,.453),
	vec3(.666,.572,.451),vec3(.004,.557,.593),vec3(.081,.319,.035),vec3(.006,.108,.073),
	vec3(.338,.644,.036),vec3(.014,.227,.122),vec3(.162,.057,.024),vec3(.227,.023,.012),
	vec3(.916,.043,.115),vec3(1.,.641,.008),vec3(.116,.451,.023),vec3(.462,.262,.737),
	vec3(.091,.456,.926),vec3(.216,.82,.958),vec3(.824,.936,.974),vec3(.061,.049,.079),
	vec3(.993,.192,.019),vec3(.029,.028,.049),vec3(.014,.345,.317),vec3(.899,.097,.171),
	vec3(1.,.204,.008),vec3(1.,.321,.159),vec3(.294,1.,.044),vec3(1.,.011,.388),
	vec3(.014,.059,.418),vec3(.359,.011,.033),vec3(.527,.76,.99),vec3(.022,.192,.395),
	vec3(.271,.041,.262),vec3(.051,.042,.216),vec3(.019,.821,.791),vec3(1.,.072,.005),
	vec3(.788,.019,.471),vec3(.148,.611,.379),vec3(.059,.021,.011),vec3(.917,.817,.592)
);

#include "hover.gdshaderinc"

#include "form_mix.gdshaderinc"

void vertex(){
	form_mask=form_coverage(VERTEX_ID,MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	slot=int(clamp(floor(UV.x),.0,59.));
	local_p=VERTEX;
	seed=motion==13 ? fract(.316*float(INSTANCE_ID)+.15) : chassis_seed(MODEL_MATRIX[3].xz);
	// UV2 is the centre of a rotor. The bell, trim and cooling
	// slots in the very same MultiMesh all have a zero in this field.
	if(motion==9 && dot(UV2,UV2)>.5){
		bool vertical=abs(UV2.x)>.5;
		float rate=vertical?(UV2.x<0.?-1.:1.)*1.76:.86;
		float theta=rate*(.88+.24*seed)*wind+seed*3.13;
		float c=cos(theta),s=sin(theta);
		mat2 turn=mat2(vec2(c,s),vec2(-s,c));
		if(vertical){
			VERTEX.xy=UV2+turn*(VERTEX.xy-UV2);
			NORMAL.xy=turn*NORMAL.xy;
		}else{
			VERTEX.xz=turn*VERTEX.xz;
			NORMAL.xz=turn*NORMAL.xz;
		}
	}
	if(motion==12){
		// The vanes, hub and three tilted rings are one rigid instrument.
		// The race clock stops it on pause, including in the preview.
		float theta=(.194+.069*seed)*wind;
		float c=cos(theta),s=sin(theta);
		mat2 orbit=mat2(vec2(c,s),vec2(-s,c));
		VERTEX.xz=orbit*VERTEX.xz;
		NORMAL.xz=orbit*NORMAL.xz;
	}
	mat3 axes=mat3(MODEL_MATRIX);
	vec3 span=vec3(dot(axes[0],axes[0]),dot(axes[1],axes[1]),dot(axes[2],axes[2]));
	world_n=normalize(axes*(NORMAL/max(vec3(.000001),span)));
	if(motion==1){
		float t=wind*1.63+seed*9.521;
		float amplitude=smoothstep(.04,4.1,local_p.y);
		float sway=sin(t+.283*local_p.y)+.41*sin(2.71*t+local_p.z*.61);
		VERTEX.xz+=amplitude*.171*vec2(sway,.57*cos(t*.793));
	}else if(motion==2){
		VERTEX+=chassis_motion(seed,wind);

	}
	world_p=(MODEL_MATRIX*vec4(motion==1?local_p:VERTEX,1.)).xyz;
}

#ifdef NEAR_BOOM
#include "sightline.gdshaderinc"
#endif

void fragment(){
	if(skip_form(FRAGCOORD.xy,form_mask))discard;
#ifdef NEAR_BOOM
	if(blocks_car(VERTEX,CAMERA_POSITION_WORLD,FRAGCOORD.xy,false)) discard;
#endif
	int i=slot;
	vec3 n=normalize(world_n);
	vec3 axis=abs(n);
	bool top=axis.y>.71;
	vec2 uv=top?world_p.xz:(axis.x>axis.z?world_p.zy:world_p.xy);
	if(!top)uv.y*=-1.;
	// Keep the grain attached to the rotating vanes.
	if(motion==9 && dot(UV2,UV2)>.5){
		uv=abs(UV2.x)>.5?vec2(local_p.x,-local_p.y):local_p.xz;
	}
	if(motion==12 || motion==13){
		uv=top?local_p.xz:vec2(local_p.x-.46*local_p.z,-local_p.y);
	}
	float occlusion=clamp(UV.y,.21,1.);
	float shade=(.48+.52*occlusion)*(.94+.113*seed);
	float edge=1.-clamp(abs(dot(n,normalize(CAMERA_POSITION_WORLD-world_p))),0.,1.);
	bool lit=(i>=11 && i<=14) || i==40 || i==46 || i==47 || i==55;
	bool rock=(i>=20 && i<=24) || i==39 || i==41;
	bool flora=(i>=26 && i<=35) || (i>=42 && i<=45) || i==56 || i==57 || i==58;
	bool ice=i==36 || i==37 || i==38 || i==50;
	vec3 base=paint[i]*shade;
	if(motion>=11){
		// Dark housings and safety markings retain their value. Only
		// enamel trim and bead lights take the local signature colour.
		if(i==4 || i==5 || i==48) base=mix(base,enamel.rgb*shade,.63);
		if(motion==13 && (i==6 || i==7)) base=mix(base,enamel.rgb*shade,.88);
		if(i==22 || i==1) base*=vec3(.97)+.14*enamel.rgb;
	}
	vec3 light=vec3(0.);
	vec3 fill=vec3(0.);
	float metal=.194;
	float rough=.35;
	float coat=.38;
	if(motion==8){
		// A single sheet turns once around each prism. The deeper layer
		// shifts with the eye, so trapped bubbles sit behind the rind.
		float h=clamp(UV2.y,0.,1.);
		bool cap=i==38;
		vec2 chart=cap?world_p.xz*.122:UV2*vec2(1.,-1.621);
		chart+=seed*vec2(.416,.719);
		vec3 sample_ice=texture(cast_albedo,chart).rgb;
		vec3 cover=texture(cast_arm,chart).rgb;
		vec2 slope=(texture(cast_normal,chart).rg-.5)*vec2(2.,-2.);
		float here=1.-smoothstep(74.,241.,length(VERTEX));
		vec3 detail=growth_gradient(world_p,n,chart,slope);
		vec3 eye=normalize(CAMERA_POSITION_WORLD-world_p);
		vec3 ray=eye-dot(eye,n)*n;
		vec2 turn=vec2(dot(ray,vec3(-n.z,.0,n.x)),ray.y);
		vec2 core_uv=chart*2.+vec2(.214,.517)+.067*turn+.028*slope;
		float internal=texture(cast_albedo,core_uv).g;
		float cracks=smoothstep(.193,.796,sample_ice.g);
		float cloud=smoothstep(.052,.674,sample_ice.b);
		float glare=edge*edge;
		float dust=smoothstep(.44,.943,n.y+.237*cloud+.19*h);
		if(cap)dust=.94;
		float depth=clamp(.19+.55*h+.21*seed+.11*n.y+.09*internal,.0,1.);
		vec3 blue=mix(vec3(.019,.079,.311),vec3(.11,.617,.854),depth*depth);
		blue*=vec3(.81+.24*seed,.82+.21*seed,1.);
		blue=mix(blue,vec3(.472,.812,.987),clamp(.51*cloud+.302*internal+.131*glare,.0,.76));
		blue=mix(blue,vec3(.814,.937,1.),cracks*.76);
		base=mix(blue,vec3(.789,.924,.987)*(.827+.256*cloud),dust)*shade;
		n=normalize(n+detail*(.314+.71*here));
		occlusion*=.47+.53*cover.r;
		fill=blue*(.069+.191*h+.092*internal);
		light=blue*(.038+.177*glare+.081*internal+.083*cracks)*(.84+.16*occlusion);
		rough=mix(.123+.373*cover.g,.69,dust*.87);
		coat=.612-.491*dust;
		metal=.014;
	}else if(motion==6){
		// One family of porous reef limestone and pink algae. The
		// continuous second chart wraps both sides of each sponge lip.
		bool sponge=i==17;
		float h=clamp(UV2.y,0.,1.);
		vec3 tile;
		vec3 cover;
		vec3 detail;
		if(sponge){
			vec2 chart=UV2*vec2(2.,-3.52)+seed;
			tile=texture(cast_albedo,chart).rgb;
			cover=texture(cast_arm,chart).rgb;
			vec2 grit=texture(cast_normal,chart).rg*vec2(2.,-2.)+vec2(-1.,1.);
			detail=growth_gradient(world_p,n,chart,grit);
		}else{
			// A smooth rim can have a nearly vertical geometric face.
			// Blend the three projections with the same weights across
			// pigment, crevices and relief so no face stretches into lines.
			vec3 w=projection_weights(world_p,n);
			vec3 pos=world_p*vec3(.098,-.098,.098)+seed;
			tile=stone_sample(cast_albedo,pos,w);
			cover=stone_sample(cast_arm,pos,w);
			detail=rock_normal(cast_normal,pos,w,n);
		}
		float facing=smoothstep(-.46,.67,n.y);
		float distance_blend=1.-smoothstep(72.,215.,length(VERTEX));
		occlusion*=.41+.59*cover.r;
		base=mix(vec3(.021,.055,.163),tile*vec3(.741,.889,1.16),.37+.49*facing);
		metal=.017;
		coat=.034;
		rough=.364+.486*cover.g;
		if(sponge){
			float value=dot(tile,vec3(.269,.653,.078));
			float pores=clamp(.24+1.93*value+.33*cover.r,.35,1.29);
			float rim=smoothstep(.552,.643,h)*(1.-smoothstep(.691,.779,h));
			float tissue=smoothstep(.261,.621,h);
			float folds=.5+.5*cos(UV2.x*TAU*8.+seed*6.28+.41*h);
			vec3 stalk=mix(vec3(.077,.006,.173),vec3(.016,.052,.346),seed);
			vec3 pigment=mix(vec3(.653,.011,.233),vec3(.387,.016,.564),seed);
			vec3 crown=mix(vec3(.927,.157,.171),vec3(1.,.684,.283),.21+.68*cover.r);
			base=mix(stalk,pigment,tissue);
			base=mix(base,crown,.939*rim);
			base=mix(base,vec3(.029,.002,.042),smoothstep(.691,.872,h));
			base*=pores*(.86+.194*folds);
			light+=base*(.126+.24*rim);
			rough=.412+.31*cover.g;
			fill=base*.128;
			coat=.178;
		}else{
			// Cooler encrustation in the lower hollows, pale sunlit caps.
			float crown=smoothstep(.9,10.6,local_p.y+3.1*tile.r);
			float growth=smoothstep(.015,.136,tile.r-tile.g);
			base*=mix(vec3(.29,.64,.76),vec3(1.05,1.,.94),crown);
			base+=vec3(.116,.018,.037)*growth*(.58+.42*crown);
		}
		base*=.37+.63*occlusion;
		n=normalize(n+detail*distance_blend*(sponge?.59:.88));
		light+=base*vec3(.28,.612,.84)*water_rays(world_p,wind)*(.22+.78*facing);
	}else if(motion==7 && (i==32 || i==44 || i==56 || i==26 || i==27 || i==34 || i==28 || i==29) && dot(UV2,UV2)>.000001){
		bool bloom=i==32 || i==44 || i==56;
		float t=clamp(UV2.y,0.,1.);
		float side=2.*UV2.x-1.;
		vec2 chart=bloom?blossom_chart(side,t):anthurium_chart(side,t);
		vec2 slope;
		if(bloom){
			vec3 petals=texture(petal,chart).rgb;
			slope=texture(petal_normal,chart).xy*vec2(2.,-2.)+vec2(-1.,1.);
			float rim=smoothstep(.71,.99,max(t,abs(side)));
			vec3 petal_tint=i==44?vec3(.948,.171,.011):(i==56?vec3(.43,.007,.34):vec3(.92,.011,.09));
			vec3 nectar=i==44?vec3(.993,.593,.037):vec3(.93,.083,.234);
			base=mix(petal_tint,nectar,.52*rim+.28*(1.-t));
			base*=.337+1.62*dot(petals,vec3(.213,.715,.072));
			light=base*(.16+.1*rim);
		}else{
			base=texture(leaf,chart).rgb;
			slope=texture(leaf_normal,chart).xy*vec2(2.,-2.)+vec2(-1.,1.);
			base*=mix(vec3(.781,1.31,.943),vec3(1.14,1.68,.74),seed)*(.64+.589*t);
			base=mix(base,vec3(.221,.372,.057),.57*(1.-smoothstep(.0,.053-.026*t,abs(side))));
			light=base*.079;
		}
		n=normalize(n+growth_gradient(world_p,n,chart,slope)*.885);
		base*=shade;
		rough=.556;
		metal=.0;
		coat=.201;
		fill=base*.387;
	}else if(lit){
		float sweep=.5+.5*cos(wind*1.89+seed*5.2+local_p.z*.73+.22*local_p.x);
		float highlight=sweep*sweep;
		float value=i==40 || i==55?1.38+1.24*highlight:1.04+.48*highlight;
		light=paint[i]*value*(.61+.39*occlusion);
		if(motion>=11 && (i==12 || i==46)){
			float travel=sin(local_p.y*.89-wind*2.7+seed*3.1);
			light=mix(light,enamel.rgb*value,.65)*(.87+.16*travel);
		}
		rough=.232;
		metal=.043;
	}else if(flora){
		vec3 pigment=texture(fields,world_p.xz*.122+world_p.y*.067).rgb;
		float blush=smoothstep(.289,.79,.64*pigment.g+.36*pigment.r+.113*n.y);
		base*=mix(vec3(.51,.73,.96),vec3(1.26,1.17,.791),blush);
		base*=.85+.22*smoothstep(-.36,.62,n.y);
		fill=base*vec3(.721,.716,.386);
		light=base*(.073+.064*edge*edge);
		metal=.009;
		rough=.473+.21*pigment.r;
		coat=.21;
	}else if(ice){
		vec3 grain=texture(fields,uv*.093).rgb;
		rough=i==38?.68:.193+.149*grain.r;
		coat=i==38?.13:.763;
		metal=.06;
		float frost=smoothstep(.271,.867,n.y+.351*(grain.g-.51));
		base=mix(base,vec3(.81,.939,.99)*shade,.831*frost);
		light=paint[i]*(.043+.231*edge*edge)*(.72+.6*grain.b);
	}else if(i==10){
		vec3 glance=mix(vec3(.018,.19,.382),vec3(.021,.512,.729),smoothstep(.17,.95,edge));
		light=glance*(.172+.134*seed+.24*smoothstep(.58,.93,n.y));
		rough=.153;
		metal=.623;
		coat=.939;
	}else{
		vec4 grain=texture(wear,uv*.242);
		bool polished=i==2 || i==8 || i==9;
		metal=polished?.71:(i<3?.487:.246);
		rough=(polished?.128:.171)+.206*grain.a;
		coat=polished?.64:.43;
		base*=.912+grain.b*.124;
		if(rock){
			metal=.019;
			rough=.74;
			coat=.029;
			vec3 tint=texture(fields,world_p.xz*.033+world_p.y*.016).rgb;
			base*=.72+.473*smoothstep(.2,.82,tint.r+.21*n.y);
		}
		if(length(VERTEX)<164. && motion!=2){
			vec2 local_uv=uv*cast_tile.x;
			vec3 patina=texture(cast_albedo,local_uv).rgb;
			vec3 scatter=texture(cast_arm,local_uv).rgb;
			vec2 slope=(texture(cast_normal,local_uv).xy*2.-1.)*cast_tile.z;
			float local_weight=(1.-smoothstep(54.,163.,length(VERTEX)))*cast_tile.w;
			float value=dot(patina,vec3(.2126,.7152,.0722))*cast_tile.y;
			base*=1.+local_weight*clamp((value-1.)*.39,-.27,.26);
			vec3 q=top?vec3(slope.x,0.,-slope.y):(axis.x>axis.z?vec3(0.,slope.yx):vec3(slope,0.));
			n=normalize(n+local_weight*(q-n*dot(q,n)));
			occlusion*=1.+.47*local_weight*(scatter.r-1.);
			rough+=.128*local_weight*(scatter.g-.58);
		}
	}
	float sky=smoothstep(-.61,.68,n.y);
	if((sector==7 || sector==12) && motion!=6){
		float depth=smoothstep(.0,12.,(sector==7?-10.6:-27.6)-world_p.y);
		vec2 chart=world_p.xz*.019+world_p.y*.017;
		float caustic=texture(fields,chart+wind*.009).g+texture(fields,chart.yx*.79-wind*.007).b;
		light+=base*vec3(.061,.39,.63)*sky*depth*smoothstep(.83,1.51,caustic);
	}
	NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz)*(FRONT_FACING?1.:-1.);
	ALBEDO=base;
	ROUGHNESS=clamp(rough,.12,.968);
	METALLIC=metal;
	CLEARCOAT=coat;
	CLEARCOAT_ROUGHNESS=.24;
	AO=occlusion;
	EMISSION=light;
	BACKLIGHT=fill;
}
