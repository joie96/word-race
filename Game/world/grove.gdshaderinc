// The heavy trunks and the epiphytes are opaque. Keep them out of the
// alpha-tested foliage pass and out of the machinery and building shaders.
#include "heartwood.gdshaderinc"

uniform int form = 0;
uniform float wind = 0.;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
uniform sampler2D stipe : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stipe_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D polypore : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D leaf_roughness : hint_default_white, repeat_disable, filter_linear_mipmap;
uniform sampler2D leaf : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D leaf_normal : hint_normal, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D petal : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D petal_normal : hint_normal, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D pollen : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain_normal : hint_normal, repeat_disable, filter_linear_mipmap_anisotropic;
#include "scans.gdshaderinc"
#include "stone_fields.gdshaderinc"
#include "forest_floor.gdshaderinc"
varying flat int slot;
varying flat float seed;
varying vec3 world_p;
varying vec3 world_n;

#include "form_mix.gdshaderinc"

void vertex() {
	form_mask=form_coverage(VERTEX_ID,MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	slot=int(floor(UV.x));
	seed=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(.73,.58)))*193.);
	mat3 axes=mat3(MODEL_MATRIX);
	vec3 span=vec3(dot(axes[0],axes[0]),dot(axes[1],axes[1]),dot(axes[2],axes[2]));
	world_n=normalize(axes*(NORMAL/max(vec3(.000001),span)));
	// Keep detail and shadows attached to the local resting position.
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	if(form==2) {
		float t=wind*1.27+seed*9.526;
		float reach=smoothstep(.04,13.,-VERTEX.y);
		float wave=sin(t+.28*VERTEX.y+VERTEX.x*.137)+.34*sin(t*2.15+.81*VERTEX.z);
		VERTEX.xz+=reach*.21*vec2(wave,cos(t*.79+.277*VERTEX.x)*.71);
	}else if(form==4) {
		float t=wind*1.63+seed*9.521;
		float amplitude=smoothstep(.04,4.1,VERTEX.y);
		float sway=sin(t+.283*VERTEX.y)+.41*sin(2.71*t+VERTEX.z*.61);
		VERTEX.xz+=amplitude*.171*vec2(sway,.57*cos(t*.793));
	}else if(form==5 || form==6 || form==7) {
		float reach=clamp(UV2.y,.0,1.);
		float gust=wind*1.92+seed*5.87+VERTEX.z*.13;
		float flutter=.097*sin(gust)+.05*sin(gust*2.76+VERTEX.x*.81);
		VERTEX.xz+=reach*reach*vec2(flutter,flutter*.61);
		if(form!=5)VERTEX.y+=.043*reach*reach*UV2.x*sin(gust*1.61);
	}
}

#ifdef NEAR_BOOM
#include "sightline.gdshaderinc"
#endif

// Match each folded mesh to a single scanned blade. Coordinates are
// measured on the 2K source charts, independent of the mip selected.
// Keep a small inset even at the tip, to avoid sampling the next plant.
vec2 blade_chart(float s,float t) {
	if(form==5) {
		return vec2(216.+1180.*t,574.+8.*t+s*(117.-95.*t))/2048.;
	}
	if(form==6) {
		float w=69.+253.*pow(max(.0,sin(PI*t)),.61);
		return vec2(487.-52.*t+s*w,823.-731.*t)/2048.;
	}
	return anthurium_chart(s,t);
}

void fragment() {
	if(skip_form(FRAGCOORD.xy,form_mask))discard;
#ifdef NEAR_BOOM
	if(blocks_car(VERTEX,CAMERA_POSITION_WORLD,FRAGCOORD.xy,false)) discard;
#endif
	vec3 n=normalize(world_n);
	vec3 p=world_p;
	vec3 axis=abs(n);
	vec2 plane=axis.y>.72?p.xz:(axis.x>axis.z?p.zy:p.xy);
	int i=slot;
	float shade=clamp(UV.y,.13,1.);
	vec3 base=vec3(.0);
	vec3 light=vec3(.0);
	vec3 back=vec3(.0);
	float coat=.17;
	float rough=.54;
	float ao=.21+.79*shade;
	if(form==0 && (i==13 || i==34 || i==31)) {
		vec3 surface;
		heartwood(p,UV2,n,shade,seed,length(VERTEX),base,surface,ao,rough,coat);
		if(i==31)base=mix(base,vec3(.029,.121,.011)*ao,.38);
		if(i==34)base*=vec3(.51,.43,.42);
		light=base*(.078+.047*max(0.,n.y));
		n=surface;
	}else if(form==0 && (i==15 || i==17)) {
		float cover;
		leaf_litter(stone_space(fields,p),n,base,ao,rough,cover);
		light=base*(.176+.107*cover);
		coat=.126+.129*cover;
	}else if(form==5 || form==6 || (form==7 && (i==10 || i==11))) {
		// Signed coordinates straddle the full blade, including the torn
		// edges of the banana leaves. A curved midrib catches the sun.
		bool broad=form!=5;
		float t=clamp(UV2.y,0.,1.);
		float u=abs(UV2.x);
		vec2 chart=blade_chart(UV2.x,t);
		vec3 tissue=texture(leaf,chart).rgb;
		vec2 relief=texture(leaf_normal,chart).xy*vec2(2.,-2.)+vec2(-1.,1.);
		float luma=dot(tissue,vec3(.213,.715,.072));
		float value=luma*(form==5?10.2:(form==6?39.75:21.25));
		float edge=smoothstep(.911,1.,u);
		float midrib=1.-smoothstep(.007,broad?.057:.033,u);
		float translucency=.5+.5*clamp(n.y,-1.,1.);
		float halo=1.-abs(dot(n,normalize(CAMERA_POSITION_WORLD-p)));
		float age=clamp(.173+.54*t+.21*seed+(i==10?.093:-.063),0.,1.);
		vec3 young=broad?mix(vec3(.111,.337,.019),vec3(.31,.562,.037),seed):
			mix(vec3(.044,.27,.12),vec3(.144,.386,.034),.37+.53*seed);
		vec3 deep=i==31?vec3(.004,.069,.021):vec3(.012,.103,.029);
		if(!broad)deep=mix(deep,vec3(.008,.113,.087),.48);
		float pigment=smoothstep(.57,1.55,value);
		base=mix(deep,young,age*(.49+.51*pigment));
		base*=mix(vec3(1.),min(vec3(1.74),tissue/max(.003,luma)),.28);
		base=mix(base,vec3(.369,.616,.086),.58*midrib+.092*edge);
		if(!broad)base=mix(base,vec3(.584,.513,.055),.73*edge);
		base*=(.442+.614*min(1.63,value))*(.487+.49*t+.24*shade);
		ao=(.39+.61*smoothstep(.0,.68,t))*(.48+.52*shade);
		float focus=1.-smoothstep(41.,149.,length(VERTEX));
		n=normalize(n+focus*growth_gradient(p,n,chart,relief)*.872);
		back=base*vec3(.416,.487,.187)*(.58+.42*translucency);
		light=base*(.125+.11*halo+.068*seed)*ao;
		rough=clamp(.49-.097*midrib-.164*pigment+.079*(1.-t),.263,.62);
		coat=.26+.182*pigment;
	}else if(form==3) {
		// In the near layer, individual cavities under the shelf and narrow
		// ridges above it. Away from the car the mip chain retains the tint.
		bool under=i==23 || i==59;
		vec2 chart=vec2(.5*UV2.x+(under?.0:.5),UV2.y);
		vec4 shell=texture(polypore,chart);
		vec2 ridges=2.*shell.rg-1.;
		float r=clamp(length(UV2-.5)/.466,.0,1.);
		float fresh=.38*seed+.62*shell.b;
		float rim=smoothstep(.86,.997,r);
		if(under){
			float layer=clamp(.17+.37*r+.38*fresh+.19*shell.b,.0,1.);
			vec3 butter=mix(vec3(.478,.164,.021),vec3(.923,.633,.261),layer);
			base=butter*max(.31,1.08-1.11*shell.a);
			if(i==59)base=mix(base,vec3(.977,.837,.514),.76);
			base=mix(base,vec3(.988,.876,.571),.61*rim);
			rough=.548+.26*shell.a;
			coat=.057;
		}else{
			vec3 amber=mix(vec3(.662,.079,.014),vec3(.936,.294,.022),seed);
			vec3 honey=mix(vec3(.117,.017,.007),amber,smoothstep(.17,.966,r+.174*shell.b));
			base=mix(honey,vec3(.982,.471,.059),smoothstep(.62,.951,r)*(.449+.437*shell.b));
			base*=(.73+.39*shell.b)*(1.-.216*shell.a);
			base=mix(base,vec3(.98,.739,.401),.856*rim);
			rough=.325+.225*shell.a;
			coat=.277;
		}
		float close=1.-smoothstep(27.,179.,length(VERTEX));
		n=normalize(n+growth_gradient(p,n,UV2,ridges)*(.514+.517*close));
		ao*=1.-.29*shell.a;
		base*=.327+.673*shade;
		light=base*(.125+.076*rim);
		back=base*.234;
	}else if(form==2 && (i==26 || i==28 || i==34)){
		// Five traced blades, each with a matching edge, vein and wax layer.
		// Sampling the original chart directly also makes the gradients
		// continuous at a rounded side lobe.
		vec3 blade=texture(leaf,UV2).rgb;
		vec2 relief=texture(leaf_normal,UV2).rg*vec2(2.,-2.)+vec2(-1.,1.);
		float wax=texture(leaf_roughness,UV2).r;
		float grain=dot(blade,vec3(.226,.677,.097));
		float veins=smoothstep(.143,.491,blade.r+.119*blade.g);
		float fresh=clamp(.041+.318*seed+(i==28?.596:(i==34?.061:.244)),0.,1.);
		float outer=.08+.92*shade;
		vec3 hue=mix(vec3(.068,.534,.369),vec3(.571,1.253,.436),fresh);
		vec3 rib=mix(vec3(.032,.059,.018),vec3(.156,.182,.047),fresh);
		base=(blade*hue+rib*veins)*(.33+.659*outer);
		vec3 wrinkle=growth_gradient(p,n,UV2,relief);
		n=normalize(n+wrinkle*1.07);
		ao=.36+.64*outer;
		back=base*vec3(.407,.542,.171)*(.72+.286*fresh);
		rough=clamp(.243+.421*wax-.168*grain,.32,.78);
		coat=.207-.103*wax;
		light=base*(.089+.038*fresh+.027*veins);
	}else if(form==2){
		// The longer cords and thin leaf stalks share the same plant scan.
		float lengthwise=(i==29?2.54:1.)*UV2.y;
		float grain_angle=UV2.x+seed;
		vec2 chart=vec2(.036+.923*(1.-abs(fract(.5*lengthwise)*2.-1.)),grain_angle);
		vec3 fibres=texture(stipe,chart).rgb;
		vec2 slope=texture(stipe_normal,chart).rg*vec2(2.,-2.)+vec2(-1.,1.);
		float rib=sin(TAU*(6.*grain_angle+.47*lengthwise));
		float fresh=clamp(.19+.26*seed+.173*UV2.y+.119*rib+(i==27?.165:.0),.0,1.);
		vec3 vine=mix(vec3(.016,.038,.007),vec3(.119,.292,.034),fresh);
		float grain=clamp(dot(fibres,vec3(.241,.712,.047)),.05,.72);
		base=vine*(.309+.981*grain+.332*shade);
		n=normalize(n+growth_gradient(p,n,chart,vec2(.62,.44)*slope+vec2(0.,.094*rib)));
		rough=.579+.128*grain;
		coat=.094;
		light=base*.084;
		back=base*.187;
	}else if((form==0 && i>=10 && i<=12) ||
			 ((form==4 || form==8) && (i==26 || i==28 || i==29 || i==34))) {
		float t=clamp(UV2.y,.0,1.);
		float side=2.*UV2.x-1.;
		vec2 chart=blade_chart(side,t);
		vec3 blade=texture(leaf,chart).rgb;
		vec2 slope=texture(leaf_normal,chart).xy*vec2(2.,-2.)+vec2(-1.,1.);
		float value=dot(blade,vec3(.213,.715,.072))*21.49;
		float front=clamp(.24*value+.33*t+.218*seed,.0,1.);
		float rib=1.-smoothstep(.007,.067,abs(side));
		if(i==10 || i==28)front=min(1.,front+.117);
		vec3 tip=mix(vec3(.067,.393,.041),vec3(.302,.54,.028),seed*.71+.239*t);
		vec3 core=vec3(.004,.061,.022);
		if(i==12) {
			float tint=.5+.5*sin(p.z*.121+p.y*.079+p.x*.173+23.*seed);
			core=mix(vec3(.151,.003,.084),vec3(.436,.019,.016),tint);
			tip=mix(vec3(.989,.034,.197),vec3(1.,.317,.012),tint);
		}
		base=mix(core,tip,smoothstep(.153,1.08,front))*(.36+.64*shade);
		base*=.337+.61*clamp(value,.08,1.635)+.31*rib;
		if(i==29)base*=vec3(.317,.791,1.31);
		n=normalize(n+.931*growth_gradient(p,n,chart,slope));
		light=base*.121;
		back=base*vec3(.676,.849,.29);
		rough=.493-.146*rib+.067*t;
		coat=.254;
	}else if((form==4 || form==8) && (i==32 || i==35 || i==44 || i==56)) {
		// Shape the colour around the centre of each corolla. Small veins
		// and folds in the highlights follow the isolated Gazania petal.
		float t=clamp(UV2.y,0.,1.);
		float side=2.*UV2.x-1.;
		vec2 chart=blossom_chart(side,t);
		vec3 rgb=texture(petal,chart).rgb;
		vec2 slope=texture(petal_normal,chart).xy*vec2(2.,-2.)+vec2(-1.,1.);
		float fiber=dot(rgb,vec3(.213,.715,.072))*2.43;
		float lip=smoothstep(.791,1.,max(t,abs(side)*.88));
		vec3 rose=i==32?vec3(.913,.006,.094):vec3(.49,.009,.247);
		vec3 petal_tint=i==44?vec3(1.,.177,.011):rose;
		vec3 edge=i==44?vec3(1.,.533,.049):(i==56?vec3(.923,.093,.494):vec3(.993,.096,.183));
		vec3 heart=i==56?vec3(.131,.002,.078):vec3(.413,.037,.006);
		if(i==35) {
			petal_tint=mix(vec3(.267,.028,.431),vec3(.623,.017,.399),seed);
			edge=mix(vec3(.624,.219,.853),vec3(.989,.248,.613),seed);
			heart=vec3(.126,.002,.081);
		}else if(i!=56) {
			petal_tint*=mix(vec3(1.,.673,.78),vec3(1.,1.296,1.217),seed);
		}
		base=mix(heart,petal_tint,smoothstep(.071,.649,t));
		base=mix(base,edge,.57*lip+.26*smoothstep(.21,.719,rgb.g));
		base*=clamp(.33+.738*fiber,.43,1.379)*(.51+.49*shade);
		n=normalize(n+growth_gradient(p,n,chart,slope)*1.13);
		back=base*vec3(.631,.517,.479);
		light=base*(.16+.1*lip);
		rough=.533-.104*lip;
		coat=.163;
	}else if(i==33 && (form==4 || form==8)){
		vec2 chart=UV2;
		vec3 grains=texture(pollen,chart).rgb;
		vec2 ridges=texture(grain_normal,chart).xy*vec2(2.,-2.)+vec2(-1.,1.);
		float core=1.-smoothstep(.049,.491,length(chart-.5));
		base=mix(vec3(.729,.124,.007),vec3(.997,.643,.041),clamp(grains.g+.417*core,.0,1.));
		base*=(.795+.349*grains.r)*(.55+.45*shade);
		n=normalize(n+growth_gradient(p,n,chart,ridges)*.934);
		light=base*(.178+.077*core);
		back=base*.18;
		rough=.739;
		coat=.053;
	}else {
		// Leaf stems, filaments and flower buds.
		vec3 fiber=texture(fields,plane*.147+p.y*.066).rgb;
		base=vec3(.019,.136,.047);
		if(i==23)base=vec3(.889,.653,.181);
		if(i==27 && form==4){
			float rib=.5+.5*cos(UV2.x*TAU*7.);
			base=mix(vec3(.012,.124,.037),vec3(.114,.351,.033),.34*rib+.61*UV2.y);
			rough=.59-.129*rib;
			coat=.184;
		}
		if(i==32)base=vec3(.913,.017,.089);
		if(i==33)base=vec3(.953,.637,.018);
		if(i==44)base=vec3(.956,.197,.016);
		if(i==45) {
			float ribs=.5+.5*cos(UV2.x*TAU*(form==4?5.:6.));
			float cup=smoothstep(.22,.96,UV2.y);
			vec3 bud=mix(vec3(.019,.079,.014),vec3(.148,.249,.022),ribs*cup);
			base=mix(bud,vec3(.51,.185,.021),.483*cup);
			rough=.548-.127*ribs;
			coat=.193;
		}
		base*=(.33+.67*shade)*(.79+.42*fiber.g);
		light=base*.151;
		back=base*.39;
	}
	NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz)*(FRONT_FACING?1.:-1.);
	ALBEDO=base;
	ROUGHNESS=rough;
	CLEARCOAT=coat;
	CLEARCOAT_ROUGHNESS=.29;
	AO=ao;
	EMISSION=light;
	BACKLIGHT=back;
}
