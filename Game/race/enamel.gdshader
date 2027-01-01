shader_type spatial;
#include "diecast.gdshaderinc"
// Paint and printed graphics share a clear coat. All transfers are in model
// space so they continue across the seams between the shell, sills and doors.
uniform sampler2D pearl : repeat_enable, filter_linear_mipmap;
uniform sampler2D weave : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
uniform sampler2D markings : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D deck : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D team_name : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D dune : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D vinyl : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform bool decorated = false;
uniform vec4 fit = vec4(1.,2.5,.2,1.);
uniform float sill = 1.;
uniform int car = 0;
uniform int number = 1;
uniform int team = 0;
uniform vec2 label = vec2(.49,.0);
uniform int surface = 0; // 0 base enamel, 1 accent paint, 2 alloy, 3 boards
uniform vec4 lacquer : source_color = vec4(.06,.46,.88,1.);
uniform vec4 tint : source_color = vec4(.6,.65,.7,1.);
uniform vec4 accent : source_color = vec4(1.,.55,.08,1.);
varying vec3 p;
varying float up;
varying float back;

void vertex() {
	p = VERTEX;
	up = NORMAL.y;
	back = NORMAL.z;
}

float band(float x, float width) {
	float step_size = max(.0001,fwidth(x));
	return (1.-smoothstep(width,width+step_size,abs(x)))*min(1.,width*2./step_size);
}

vec4 print_at(vec2 uv) {
	vec2 dist = abs(uv-.5);
	vec4 ink = texture(markings, uv);
	ink.a *= 1.-step(.4999,max(dist.x,dist.y));
	return ink;
}

void fragment() {
	vec3 base = surface==0 ? lacquer.rgb : (surface==1 ? accent.rgb : tint.rgb);
	vec3 flake = texture(fields,(p.xz+p.y*vec2(.81,.47))*vec2(.69,.54)).rgb;
	float side = abs(p.x);
	float plate = 0.;
	vec3 white = vec3(.91,.967,1.);
	vec3 dark = vec3(.006,.013,.024);
	// One continuous print, unrolled over the shoulders into the sills.
	// Use a measured local envelope instead of a view-dependent normal:
	// seams, split panels and the boards keep the same coordinates.
	if (decorated && surface!=6) {
		bool hood = surface==4 && (number==23 || number==20) && p.z< -1.01 && p.y>.775 && side<.714;
		if (surface==0 || surface==1 || surface==3 || hood) {
			float span = side / fit.x;
			float down = clamp((fit.w-p.y)*sill,0.,1.05);
			float cross_body = .51*span + .446*down*smoothstep(.36,.88,span);
			float longitudinal = (p.z+fit.y)*fit.z;
			if (surface==3) {
				// Twin boards show two inset strips of the same print.
				cross_body = .27 + 1.14*(side-.406);
			}
			vec2 coord = vec2(.5+sign(p.x)*cross_body*.5,longitudinal);
			base = texture(vinyl,coord).rgb;
			plate = smoothstep(.032,.19,length(base-lacquer.rgb))*.73;
		}
	} else {
		if(surface==0 || surface==1) {
			// Pinstripes follow the haunches, wrapping down onto the nose.
			float line = side;
			if (number==36 || number==8 || number==6 || number==7 || number==10 || number==11 ||
					number==14 || number==16 || number==17 || number==19 || number==20 || number==21 || number==23 ||
					number==24 || number==28 || number==33 || number==35) {
				if(number==20 && surface==1) base=vec3(.963,.682,.004);
				if(number==28 && surface==0) {
					float arch = smoothstep(.845,.939,side);
					float shoulder = p.y+.028*abs(p.z);
					base=mix(base,vec3(.151,.128,.092),arch*smoothstep(.716,.767,shoulder)*.627);
					base=mix(base,vec3(.879,.424,.028),band(shoulder-.71,.012)*arch);
					base=mix(base,vec3(.113,.084,.061),band(shoulder-.087,.024)*arch);
				}
				if(number==8) {
					base=mix(base,vec3(.019,.011,.041),band(side-.811,.009));
					// Slender flash swept up from the shoulder to the rear haunch.
					float t=smoothstep(-1.18,1.05,p.z);
					float upper=.396+.258*t-.093*t*t;
					float printed=smoothstep(.88,.961,side)*smoothstep(-1.21,-.91,p.z)*(1.-smoothstep(.991,1.011,p.z+.59*(upper-p.y)));
					float gap=upper-p.y;
					float w=.004+.064*(1.-t)+.017*sin(3.14*t);
					base=mix(base,white,band(gap,w+.012)*printed);
					base=mix(base,mix(vec3(.006,.17,.716),vec3(.59,.995,.096),1.-t),band(gap,w)*printed);
				}
				if(number==16 && surface==1)base=vec3(.864,.316,.025);
				if(number==17 && surface==1 && p.z>.42)base=vec3(.042,.014,.021);
				if(number==6)base=mix(base,vec3(.005,.047,.259),.114);
			} else if (car==0) {
				line -= .337+.096*smoothstep(.22,2.4,-p.z);
				if(p.y>.647)line+=.097;
				base = mix(base,white,band(line,.059));
				base = mix(base,accent.rgb,band(line-.093,.012));
				if(p.y<.37 && p.z<0.) {
					float swell = p.y+.083-p.z*.089;
					base = mix(base,vec3(.008,.66,.97),band(swell,.041));
					base = mix(base,white,band(swell+.055,.009));
				}
			} else if(surface==0) {
				float mag = float(number%7);
				float x = side-.40-.022*mag;
				float a = p.z + mag*.34;
				if(team==0) {
					x -= .082*sin(2.0*a)+.031*a;
					base = mix(base,accent.rgb,band(x,.084));
					base = mix(base,white,band(x-.117,.025));
					base = mix(base,vec3(.004,.34,.81),band(x+.122,.021));
					float side_spray = (p.y-.62+p.z*.051+.09*sin(a*1.72));
					base = mix(base,vec3(.01,.362,.73),smoothstep(.76,.94,side)*band(side_spray,.093));
				} else if(team==1) {
					x += .19*cos(2.03*a);
					base = mix(base,dark,band(x,.135));
					base = mix(base,accent.rgb,band(x-.06,.049));
					base = mix(base,white,band(x+.125,.012));
					float slash = fract((p.z+.64*side)*9.)-.5;
					base = mix(base,accent.rgb,band(slash,.171)*band(x+.054,.041));
				} else if(team==2) {
					x += .11*sin(1.42*a);
					float teeth = x-.136*sin(7.*a+5.*p.y);
					base = mix(base,dark,band(teeth,.147));
					base = mix(base,accent.rgb,band(teeth-.101,.022));
					base = mix(base,vec3(.97,.41,.026),band(teeth+.055,.017));
					base = mix(base,white,band(teeth+.105,.021)*band(fract(p.z*5.+side*1.1)-.5,.186));
				} else if(team==3) {
					x += .039*sin(a*1.76);
					float fade = smoothstep(.44,.95,p.y)*(1.-smoothstep(.7,.97,side));
					base = mix(base,accent.rgb,fade*band(side,.419));
					base = mix(base,dark,band(x,.072));
					base = mix(base,vec3(1.,.51,.017),band(x-.089,.014));
					base = mix(base,white,band(x+.099,.022));
					base = mix(base,accent.rgb,band(p.y-.672,.16)*smoothstep(.843,.997,side)*.81);
				} else {
					// Pinstriped flame tongues with orange centres and a cream lip.
					float edge = x+.15*sin(a*4.83+side*2.7)+.035*sin(a*9.-side*4.1);
					float root = max(.014,.177+.086*sin(a*3.43+side*3.14));
					float flame = band(edge,root);
					base = mix(base,dark,band(edge,root+.026));
					base = mix(base,vec3(.889,.035,.002),flame);
					base = mix(base,vec3(1.,.327,.011),band(edge,root*.69));
					base = mix(base,vec3(1.,.804,.105),band(edge+.012,root*.32));
					base = mix(base,vec3(1.,.801,.103),band(edge-root,.012));
				}
			}
		} else if(surface==3) {
			// Surfboards use the same paint colours, with a different scale and axis.
			float x = side-.406;
			float y = p.z-1.10;
			float wave = x+.034*cos(p.z*4.2);
			base = mix(base,lacquer.rgb,band(wave,.12));
			base = mix(base,accent.rgb,band(x,.036));
			base = mix(base,lacquer.rgb,band(abs(wave)-.173,.013));
			float medallion = length(vec2(x,y-.04));
			base = mix(base,dark,band(medallion,.116));
			base = mix(base,accent.rgb,band(medallion-.108,.009));
			base = mix(base,white,band(medallion-.064,.026));
		}
		float height = label.x;
		float span = car==0 ? 1.64 : (car==3 ? 1.87 : 1.76);
		vec2 uv = vec2(.5-p.z*sign(p.x)/span,.5-(p.y-height)*4./span);
		bool inset = number==12 || number==19;
		bool blade = inset || car<2 || number==8 || number==36 || number==18 || number==26 || number==30 || number==31;
		if(number==17)uv=vec2(.338-(p.z-.39)*sign(p.x)/1.46,.5-(p.y-height)*2.65);
		if(number==9)uv=vec2(.338-(p.z+.421)*sign(p.x)/1.169,.5-(p.y-.539)*3.11);
		if(number==23)uv=vec2(.5-p.z*sign(p.x)/1.682,.5-(p.y-.748)*1.79);
		if(number==21)uv=vec2(.5-(p.z-.019)*sign(p.x)/1.606,.5-(p.y-.584)*2.46);
		// Narrow open-wheel cars carry a separate printed race board. Projecting
		// the same digits over the cowling and wishbones would duplicate them.
		if(surface==6){
			float span_board=number==26 ? .409 : .43;
			if(number==19) span_board=.403;
			if(number==12) span_board=.331;
			float board_at=car<4 || number==36 ? span*.162:.255;
			if(number==12) board_at=-.535*sign(p.x);
			vec2 local=vec2(board_at-p.z*sign(p.x),height-p.y)/span_board;
			uv=vec2(.338,.5)+local*vec2(.274,1.094);
		}
		vec4 ink = print_at(uv);
		// The die-cut panel covers a step in the intake. Keep the flames on
		// the surrounding sill, away from the recess and the grille underneath.
		if(inset && surface!=6){
			ink.a *= float(number==19 && surface==1);
		}
		if(blade && surface!=6){
			ink.a *= smoothstep(.146,.165,abs(uv.x-.338));
		}
		// Keep metal tubes, bolts and trim free of door graphics. The solid
		// gold skirts on Xyron and the vented Snapfire never carry a plaque.
		if(surface==2 || surface==5 || number==8 || number==36 || number==16 || number==22) ink.a=0.;
		if(number==28 && surface!=0) ink.a=0.;
		if(number==17) ink.a*=float(surface==0)*(1.-smoothstep(.31,.426,abs(p.z-.39)));
		if(number==9) ink.a*=float(surface==0)*(1.-smoothstep(.194,.317,abs(p.z+.421)));
		if(number==23 && (surface!=0 || p.y<.441 || p.y>1.029))ink.a=0.;
		if(number==21 && (surface!=0 || abs(p.z)>.842 || p.y<.34 || p.y>.82))ink.a=0.;
		plate = ink.a*smoothstep(blade ? .441 : .721,blade ? .533 : .856,side);
		base = mix(base,ink.rgb,plate);
		// An unbroken vector transfer follows the bonnet, roof or rear deck.
		// Window and wheel geometry each have their own material. Fade out at
		// the turned-down edges of the pressing, before the wrap hits the sill.
		bool stamped_hood = surface==4 && (number==23 || number==20) && p.z< -1.01 && p.y>.775 && side<.714;
		if((surface==0 || surface==1 || stamped_hood) && p.y>(car<4 || number==36 ? .007 : .47)) {
			vec4 art = texture(deck,vec2(.5)+p.xz/vec2(2.56,5.6));
			float mask=art.a*smoothstep(.107,.44,up);
			// Keep the cockpit floor free from paint meant for the roof above.
			float floor_level=car<4 || number==36 ? (car==3?.969:.551):1.123;
			float cabin=1.-smoothstep(.59,.72,side);
			float top_span=car==0 ? .813:(number==14?.645:number==10 || number==7?.943:.756);
			if(abs(p.z-label.y)<top_span && p.y<floor_level && p.y>.14)mask*=1.-cabin;
			if(number==1 && p.z>.02)mask*=1.-smoothstep(.0,.52,p.z);
			if(number==1 && p.z> -1.996 && p.y<.678)mask=0.;
			if(number==28 && (p.z>.61 || p.y<.732 || (p.y>.941 && side>.712 && p.z<-.5)))mask=0.;
			if(number==10 && p.z>.42 && p.y<1.148 && side<.59)mask=0.;
			if(number==16 && p.z>2.307)mask=0.;
			if(number==10 && p.z>2.23)mask=0.;
			if((number==23 || number==24) && p.y<1.346 && p.z> -1.37 && p.z<1.82) mask*=smoothstep(.59,.745,side);
			if(number==21 && p.z<0. && side<.348)mask=0.;
			if(number==17 && p.x*p.x>.395 && p.z>1.3)mask=0.;
			if(number==7 && p.z>1.44)mask*=1.-smoothstep(.568,.664,side);
			if(number==35 && p.z>2.29)mask*=1.-smoothstep(2.29,2.447,p.z);
			base = mix(base,art.rgb,mask);
			plate = max(plate,mask);
		}
	}
	// The horizontal team lettering is printed on the back of the casting.
	if(back>.12 && p.z>1.92 && (surface==0 || surface==4 || surface==5)) {
		vec2 sz=vec2(.84,.152);
		float y=.213;
		float on=0.;
		if(number==17 && surface==4 && p.z>2.012){on=1.;y=.366;sz=vec2(.841,.16);}
		if(number==11 && p.z>2.381){on=1.;y=.463;sz=vec2(1.11,.141);}
		if(number==24 && p.z>2.29){on=1.;y=.608;sz=vec2(.613,.095);}
		if(number==28 && p.z>2.086){on=1.;y=.563;sz=vec2(.604,.119);}
		if(number==3 || number==9 || number==29) {
			on=1.; y=.806; sz=vec2(.547,.116);
		}
		vec2 tuv=vec2(.5)+vec2(p.x,y-p.y)/sz;
		vec4 sign_ink=texture(team_name,tuv);
		float opacity=on*sign_ink.a*(1.-step(.5,max(abs(tuv.x-.5),abs(tuv.y-.5))));
		if(!decorated && (number==23 || number==24 || number==28) && surface==0) {
			vec2 local=vec2(side-(number==28?.5:.719),(number==28?.574:.764)-p.y)/vec2(.39,.178);
			vec4 mark=texture(dune,local+.5);
			float enabled=1.-step(.5,max(abs(local.x),abs(local.y)));
			base=mix(base,mark.rgb,mark.a*enabled);
			plate=max(plate,mark.a*enabled);
		}
		base=mix(base,sign_ink.rgb,opacity);
		plate=max(plate,opacity);
	}
	// Microscopic chips sit in the coloured base coat. Keep screen-printed
	// transfers smooth. The physical density stays fixed in model space.
	float range_m=length(VERTEX);
	float close_up=1.-smoothstep(8.7,23.,range_m);
	vec2 sheet=p.xz+p.y*vec2(.871,-.56);
	bool enamelled=surface==0 || surface==1 || surface==3 || surface==6;
	float paint=enamelled?(1.-plate):.0;
	vec4 pigment=vec4(.5,.5,.5,.064);
	if(enamelled && close_up>.0) pigment=texture(pearl,sheet/1.28);
	float mica=max(.0,pigment.a-.079)*paint*close_up;
	float metallic_grain=(pigment.b-.5)*paint*close_up;
	vec3 tilt=vec3(pigment.r-.5,(pigment.r-.5)*.871-(pigment.g-.5)*.56,pigment.g-.5);
	vec3 normal=normalize(NORMAL);
	vec3 detail=mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*tilt;
	vec3 shell=normalize(normal+detail*(.059*paint*close_up));
	float facing=clamp(dot(shell,normalize(VIEW)),.0,1.);
	float edge_light=pow(1.-facing,2.24);
	float flake_gain=(surface==2?.035:.105)*(1.-plate);
	ALBEDO=base*(1.+(flake.b-.5)*flake_gain+.37*metallic_grain+.43*mica);
	ROUGHNESS=(surface==2?.227:.168)+.047*flake.g+.037*plate+.047*metallic_grain-.036*mica;
	METALLIC=mix(surface==2?.874:(surface==3?.15:.491),.164,plate);
	NORMAL=shell;
	CLEARCOAT=surface==2?.34:.95;
	CLEARCOAT_ROUGHNESS=.126+.026*flake.r+.06*(1.-close_up);
	EMISSION=base*(surface==2?.096:.089)+vec3(.09,.12,.19)*edge_light*.415;
	RIM=.148;
	RIM_TINT=.69;
	SPECULAR=.54;
	if(surface==4 || surface==5) {
		// 2/2 twill. The two sets of threads catch the studio strips at
		// opposite angles and filter into a single satin panel at speed.
		vec2 chart=vec2(p.x-.71*p.z,p.y+.432*p.z);
		vec2 bias_cut=mat2(vec2(.866,.5),vec2(-.5,.866))*chart/.48;
		vec4 fiber=texture(weave,bias_cut);
		float grain=mix(fiber.b-.446,(flake.g-.5)*.28,float(surface==5));
		float shaft=(fiber.a-.5)*dot(VIEW,normalize(vec3(.71,.55,.41)));
		float print_mask=1.-plate;
		float strength=(surface==4?1.:.26)*print_mask*close_up;
		ALBEDO*=1.+(.74*grain+.62*shaft)*strength;
		ROUGHNESS=mix(surface==4?.396:.31,.265,plate)+(.083*grain-.081*shaft)*strength;
		NORMAL=normalize(normal+mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*vec3(fiber.rg-.5,.0)*.26*strength);
		METALLIC=surface==4?.35:.72;
		CLEARCOAT=mix(surface==4?.62:.216,.64,plate);
		EMISSION=base*.092+vec3(.022,.032,.069)*edge_light;
		RIM=.076;
		mica=0.;
	}
	// Offline cosine-weighted visibility is in the paint vertex colours.
	// Keep the sunlight and the surface flake on the exposed shoulders.
	// Sheltered areas under the spoiler catch less sky, in every view.
	float access = clamp(COLOR.r,0.,1.);
	float open_air = smoothstep(.015,.975,access);
	AO = mix(.36,1.,open_air);
	AO_LIGHT_AFFECT = .29;
	ALBEDO *= .785+.215*open_air;
	EMISSION *= .59+.41*open_air;
	if (light_pair.x>=0.) {
		vec3 n=normalize(NORMAL);
		vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
		vec3 env=reflection(ray,ROUGHNESS,range_m);
		vec3 incident=energy(mat3(INV_VIEW_MATRIX)*n);
		float gloss=surface==2?.91:(surface==4?.41:.86);
		// A soft shoulder on the clear coat catches long strips of
		// track light. The coarser finish remains on the base metal.
		vec3 film=env;
		if(close_up>0. && surface<4){
			vec3 polished=reflection(ray,.118,range_m);
			film=mix(env,polished,.54*close_up);
		}
		float hotspot=smoothstep(.15,.83,dot(film,vec3(.2126,.7152,.0722)));
		RADIANCE=vec4(film*(1.71+hotspot*.57),gloss);
		IRRADIANCE=vec4(incident*.93,.48);
		EMISSION+=film*(.029+edge_light*.096+mica*.91)*(.46+.54*open_air);
	}else{
		EMISSION+=mica*base*.318*open_air;
	}
}
