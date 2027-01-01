// UV is in metres. UV2 holds distance to the side and ramp progress or ice chart V+2.
// COLOR stores edge visibility, bank, junction blend and compound code.
uniform vec4 bed_tile = vec4(0.);
uniform sampler2D bed_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bed_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bed_arm : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D plate_enamel : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D plate_stamp : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 resin : source_color;
uniform vec4 stripe : source_color;
uniform vec4 lamp : source_color;
uniform sampler2D wear : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 grid_line;
uniform float grid_power = 0.;
uniform sampler2D ice_pools : hint_default_black, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float ice_scale = 0.;
uniform sampler2D frost_lines : repeat_enable, filter_linear_mipmap_anisotropic;
#ifdef COURSE_ID
const int style = ROAD_STYLE;
const int sector = COURSE_ID;
#else
uniform int style = 0;
uniform int sector = 0;
#endif
uniform float time = 0.;
uniform float wetness = .2;
#include "contact.gdshaderinc"
#include "road_light.gdshaderinc"
varying vec3 world_pos;

#ifdef GLAZED
uniform vec4 gallery_entry[2];
uniform vec4 gallery_span[2];
uniform int gallery_count = 0;

// The colour buffer already contains the cloud when a transparent
// road draws. Measure how much vapour is *in front of* that panel to
// avoid a distant overpass reappearing through an opaque storm.
float through_cloud(vec3 ray,vec3 eye,vec4 entry,vec4 span){
	vec3 delta=eye-entry.xyz;
	float length_z=length(span.xyz);
	vec3 axis=span.xyz/length_z;
	float start=dot(delta,axis);
	float run=dot(ray,axis);
	if(abs(run)<.00001)run=.00001;
	vec2 t=(vec2(.0,length_z)-start)/run;
	vec2 window=clamp(vec2(min(t.x,t.y),max(t.x,t.y)),vec2(0.),vec2(1.));
	if(window.x>=window.y)return 0.;
	vec3 ortho=delta-axis*start;
	vec3 course=ray-axis*run;
	float a=max(dot(course,course),.0001);
	float b=dot(ortho,course);
	float c=dot(ortho,ortho);
	float closest=clamp(-b/a,window.x,window.y);
	float q=clamp((start+run*closest)/length_z,.0,1.);
	float inside=mix(entry.w,span.w,q);
	vec2 r=vec2(inside+3.6,inside+21.);
	vec2 w=sqrt(max(b*b-a*(c-r*r),vec2(.0)));
	vec2 enter=clamp((-b-w)/a,window.xx,window.yy);
	vec2 leave=clamp((-b+w)/a,window.xx,window.yy);
	vec2 cover=(leave-enter)*length(ray);
	return smoothstep(1.4,15.,cover.y-cover.x);
}
#endif

void vertex(){
	world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

float hair(float d,float w){
	float a=max(.001,fwidth(d)*.74);
	return (1.-smoothstep(w-a,w+a,abs(d)))*min(1.,2.*w/a);
}
float gap(float s,float interval){return (fract(s/interval+.5)-.5)*interval;}

#include "sightline.gdshaderinc"

void fragment(){
	if(blocks_car(VERTEX,CAMERA_POSITION_WORLD,FRAGCOORD.xy,true)) discard;
	vec2 p = UV;
	float x = abs(p.x);
	float y = p.y;
	float border = max(0.,UV2.x);
	float bound = COLOR.r;
	int compound = int(round(10.*COLOR.a));
	bool icy = (sector==9 || sector==13) && UV2.y>1.5;
	bool textured_arc = UV2.y < -6.;
	bool grip_lip = UV2.y < -10.;
	bool induction_lip = grip_lip || (!textured_arc && UV2.y < -2.);
	float ramp = grip_lip ? UV2.y+12. : ((icy || textured_arc) ? 0. : (induction_lip ? UV2.y+4. : UV2.y));
	// The long moulded deck has a satin skin. Give the painted insert
	// slightly different scatter without stamping the scan's colour on it.
	float near_bed=1.-smoothstep(12.,69.,length(VERTEX));
	float bed_value=.0;
	vec3 scatter=vec3(1.,.69,.0);
	vec2 grit_xy=vec2(0.);
	vec4 slabs=vec4(0.);
	bool mill=style==6 && compound==6;
	bool quay=sector==12 && compound==9 && y<2712.;
	bool pressed=mill || quay;
	if(pressed){
		// Both seams and shoulders follow the wall without using a
		// separate road mesh. Mirror the slope with the milled pattern.
		vec2 chart=vec2(x,y)/12.;
		slabs=texture(plate_enamel,chart);
		vec4 stamp=texture(plate_stamp,chart);
		scatter=vec3(stamp.b,stamp.a,slabs.a);
		grit_xy=(stamp.rg-.5)*vec2(sign(p.x),1.);
	}else if(near_bed>0.){
		vec2 bed_uv=p*bed_tile.x+vec2(.19,.71);
		vec3 aggregate=texture(bed_albedo,bed_uv).rgb;
		scatter=texture(bed_arm,bed_uv).rgb;
		grit_xy=texture(bed_normal,bed_uv).rg-.5;
		bed_value=clamp(dot(aggregate,vec3(.2126,.7152,.0722))*bed_tile.y-1.,-.51,.67)*near_bed;
	}
	vec4 gr = texture(wear,p*vec2(.123,.101));
	gr=mix(vec4(.5,.5,.65,.46),gr,.31+.29*near_bed);
	vec3 grain = texture(fields,p*.027).rgb;
	vec3 ink = stripe.rgb;
	vec3 white = vec3(.79,.865,.91);
	vec3 black = vec3(.013,.019,.027);
	vec3 base = resin.rgb;
	vec3 light = vec3(0.);
	float seam = gap(y,12.);
	float ycut = pressed ? 0. : hair(seam,.018);
	float tread = .5+.5*cos((x+.05*grain.g)*3.11);
	float groove = hair(border-1.42,.022);
	float bolt = hair(length(vec2(border-1.69,abs(seam)-.21))-.044,.014);
	float brush = .5+.5*cos(x*14.+sin(y*.19));
	float loop = smoothstep(.079,.65,COLOR.g);
	float shoulder = smoothstep(4.23,4.27,x);
	float seam_side = hair(border-2.37,.028)*bound;
	float knurl = mix(.432,hair(gap(y,.074),.016),1.-smoothstep(.028,.068,fwidth(y)));
	float grit = .32+.68*gr.b;
	// Mould flow, long abrasion streaks and a narrower band of rubber pickup.
	vec4 lines = texture(wear,p*vec2(.31,.041)+vec2(.26,.17));
	vec3 grain2 = texture(fields,vec2(p.x*.095,y*.0096)).rgb;
	float tyre_patch = smoothstep(.37,.79,grain2.r)*smoothstep(.41,.70,lines.a);
	float shine = smoothstep(.3,.73,lines.b)*.1;
	float paving = (.858+.18*gr.b)*(.976+.054*grain.r)*(.941+.09*lines.b);
	paving *= 1.+bed_value*bed_tile.w*.46+.14*near_bed*(scatter.r-1.);
	float fade = smoothstep(.44,.67,gr.b+.036*grain.g);
	float tire = .47*tread+.071*brush+.46*grain.r;
	float chevron = gap(y+x*.58,12.);
	float arrow = hair(chevron,1.18)*(1.-smoothstep(7.75,8.,x));
	float panel = hair(x-3.23,1.07);
	float road = 1.-smoothstep(7.7,7.83,x);
	if(style==0){
		base = mix(base,vec3(.15,.193,.227),road);
		float magenta=smoothstep(677.,691.,y)*(1.-smoothstep(968.,987.,y))+smoothstep(2160.,2172.,y)*(1.-smoothstep(2267.,2290.,y));
		light+=mix(lamp.rgb,vec3(.99,.026,.467),magenta)*exp(-border*1.67)*.24*bound;
	} else if(style==1){
		float check = step(.5,fract((y+border*.76)/5.));
		float rib=hair(border-1.93,1.03)*bound;
		float support=hair(gap(y,6.),.19);
		base *= .82+.21*panel;
		base = mix(base,vec3(.15,.193,.31),hair(x,1.79));
		base = mix(base,white,hair(x-1.81,.048));
		base = mix(base,black,support*.51);
		float after_landing = sector==3 ? max(step(260.,y)*(1.-step(391.,y)),step(1890.,y)*(1.-step(2029.,y))) : 0.;
		float exit_arrows=hair(gap(y+.76*abs(x-4.52),8.)-3.85,1.064)*hair(x-4.52,3.36)*after_landing;
		base=mix(base,vec3(.51,.68,.85),arrow*(.09+.18*loop)*(1.-after_landing));
		base=mix(base,vec3(.94,.74,.022),exit_arrows);
		base = mix(base,mix(black,ink,check),rib);
		base = mix(base,ink,hair(border-3.04,.046)*bound);
		light += vec3(.039,.23,.47)*hair(gap(y,6.),.041)*support;
	} else if(style==2){
		float line = hair(x-3.12,2.91);
		float slash = hair(border-1.99,1.16)*step(.5,fract((y+.62*border)/5.));
		float plates=hair(gap(x-1.5,3.),.028);
		base = mix(base,ink,max(arrow*line,slash*bound)*.86);
		base = mix(base,vec3(.13,.41,.69),hair(x,.16));
		base = mix(base,white,hair(x-7.9,.051));
		base *= 1.-.52*plates;
		light += ink*.046*arrow*line;
	} else if(style==3){
		float bevel = gap(y+max(0.,x-5.)*.9,8.);
		ycut = hair(bevel,.023);
		base *= .94+.12*step(0.,cos(y*3.14159/8.));
		base = mix(base,vec3(.43,.58,.64),hair(x,3.8)*.72);
		base = mix(base,vec3(.063,.118,.24),hair(border-1.5,.87)*bound);
		base = mix(base,white,hair(x-4.04,.036));
		base = mix(base,black,hair(x-3.96,.014));
		base = mix(base,ink,hair(x-5.22,.084));
		base = mix(base,white,hair(x-5.45,.039));
		float arrow_mark = hair(chevron,.33)*hair(x-4.18,3.8);
		base = mix(base,ink,arrow_mark*.49);
		light = lamp.rgb*(.68+.52*sin(time*2.7-y*.31))*hair(x-5.22,.064);
	} else if(style==5 || style==6){
		float dash = 1.-step(.51,fract((y+.46*border)/6.7));
		float edge = hair(border-1.88,.94)*bound;
		vec3 kerb = style==6?vec3(.022,.067,.041):white;
		float warm = hair(border-3.08,.57)*bound;
		base = mix(base,mix(kerb,ink,dash),edge*.86);
		base = mix(base,ink,warm*dash*.88);
		base = mix(base,black,hair(border-2.87,.034)*bound);
		base = mix(base,white,hair(border-3.7,.044)*bound);
		if(style==6){
			base*=.92+.19*grain.g;
		} else {
			bool polar = sector==9 || sector==13;
			bool dunes = sector==8 || sector==11;
			if(polar) {
				float cooling=hair(x-3.3,1.53);
				base = mix(base,vec3(.056,.116,.198),cooling*.54);
				base = mix(base,white,arrow*.21*loop);
				base = mix(base,vec3(.12,.21,.34),hair(x,.51));
				light = lamp.rgb*(.43+.26*sin(y*.7-time*3.))*hair(x-1.76,.027);
			}
			if(dunes) {
				// Ochre centre strip and alternating graphite footplates. The
				// painted outer line stays on the floor when a bank rises.
				float slim=hair(x,8.93);
				float bevel=max(0.,x-5.51)*.47;
				float pitch=gap(y+bevel,4.68);
				float border_band=hair(x-7.91,2.38)*bound;
				float edges=max(hair(pitch,.057),hair(abs(pitch)-2.34,.057));
				float panel_line=hair(x-5.58,.075)*step(.0,pitch);
				vec3 face=mix(vec3(.173,.186,.203),vec3(.414,.337,.251),.354+.31*gr.b);
				if(sector==8)face=mix(vec3(.297,.311,.301),vec3(.468,.401,.336),.291+.43*gr.b);
				vec3 deck=mix(vec3(.021,.028,.052),vec3(.126,.157,.189),step(.0,pitch));
				base=mix(face,deck,border_band);
				base=mix(base,vec3(.86,.417,.027),max(edges*border_band,panel_line));
				base=mix(base,vec3(.174,.068,.009),hair(x,.39));
				base=mix(base,vec3(.92,.267,.026),hair(x,.253));
				base=mix(base,vec3(.64,.217,.024),hair(x,.039));
				base=mix(base,vec3(.528,.31,.158)*(.74+.52*gr.b),smoothstep(10.,11.,x));
				base*=1.-.41*hair(gap(x+1.07,2.14),.021)*slim;
				base*=1.-.34*hair(gap(y+3.,6.),.031);
				base=mix(base,ink,arrow*.21*loop);
				if(sector==8){
					vec3 ochre=mix(vec3(.897,.474,.045),vec3(.995,.731,.179),hair(x,.213));
					base=mix(base,ochre,hair(x,.335));
					// Translucent-looking azure panels are moulded into the
					// first bank. Keep the lanes of coins in front of them.
					float panel_fade=smoothstep(165.,169.,y)*(1.-smoothstep(255.,259.,y));
					float wall=panel_fade*smoothstep(13.71,14.07,x)*loop;
					float rail=max(hair(gap(y+2.7,7.88),.17),hair(gap(x+1.79,4.12),.153));
					float head=hair(gap(y+1.396*abs(gap(x-.27,4.12)),7.88),.736);
					head*=hair(gap(x-.27,4.12),1.68);
					vec3 azure=mix(vec3(.014,.232,.821),vec3(.156,.626,.979),gr.b);
					azure=mix(azure,vec3(.023,.031,.459),max(rail,head));
					base=mix(base,azure,wall);
					light+=azure*wall*(.73+.37*head);
				}
			} else base=mix(base,white,hair(x,.102));
		}
	} else {
		// Molded sections, double-injected border, fine alignment seam.
		base = mix(base,ink,max(hair(border-1.23,.125),hair(border-.94,.024))*bound);
		base = mix(base,white,hair(x-.23,.045)*step(.38,fract(y/9.)));
		base = mix(base,ink,arrow*.16);
	}
	// Belts with different finishes share the same edge moulding.
	float centre=1.-smoothstep(3.21,3.32,3.64-border);
	float inside=smoothstep(3.18,3.23,border);
	float spine=hair(x,.09);
	float high_gloss=0.;
	float stained_glass=0.;
	float polar=0.;
	float frosting_film=0.;
	vec2 frost_pitch=vec2(0.);
	if(compound==1 && style==1){
		float cell = hair(gap(y,9.3),.19);
		float bolt_edge = hair(abs(x-4.42)-.227,.071);
		float support = max(cell,hair(x,.187));
		float clasp = hair(x-4.42,1.14)*hair(gap(y,9.3),.37);
		float bevel = max(hair(abs(gap(y,9.3))-.224,.049),hair(x-.212,.031));
		float rail_block = step(.5,fract((y+border*.76)/5.));
		float rib=hair(border-1.93,1.17)*bound;
		vec3 safety = vec3(.996,.727,.018);
		// In the first cloud circuit the twisted gallery remains clear.
		// The chevrons in Cirrus Heights are on the vertical loop.
		float gate = sector==3 ? hair(gap(y+.84*abs(x-4.23),9.3)-3.4,1.061)*pow(loop,.89) : 0.;
		gate*=hair(x-4.23,3.04)*inside;
		float near_duct=sector==1 ? step(1686.,y)*(1.-step(1990.,y)) : step(1786.,y)*(1.-step(2223.,y));
		vec3 dye=mix(vec3(.091,.212,.356),vec3(.039,.042,.212),near_duct*.86);
		base=mix(base,dye,inside*.85);
		base=mix(base,black,max(support,clasp));
		base=mix(base,vec3(.26,.41,.506),max(bevel,.43*bolt_edge*clasp));
		base=mix(base,mix(black,safety,rail_block),rib);
		base=mix(base,safety,gate);
		light=safety*gate*.21+vec3(.017,.168,.415)*bevel;
		stained_glass=max(gate,max(support,clasp));
		high_gloss=.63;
	}else if(compound==1 && (sector==9 || sector==13)){
		float chevron_ice=hair(gap(y-.69*x,8.),1.19)*inside;
		base=mix(base,vec3(.58,.68,.84),chevron_ice*.57);
		base=mix(base,vec3(.32,.44,.55),hair(x,.12));
	}else if(compound==2){
		// Seams divide the two sheets of transparent road.
		float ribs=max(hair(seam,.16),max(hair(x,.159),hair(border-1.6,.18)));
		base=mix(base,vec3(.127,.183,.243),inside*.69);
		base=mix(base,vec3(.39,.46,.54),ribs*centre);
		base=mix(base,black,hair(seam+.19,.028)*centre);
		high_gloss=.77;
	}else if(compound==3){
		base=mix(base,vec3(.87,.194,.013),inside*.86);
		base=mix(base,vec3(.86,.61,.12),max(spine,arrow*.41)*inside);
		high_gloss=.53;
	}else if(compound==4){
		base=mix(base,vec3(.163,.19,.207),inside);
		base=mix(base,white,spine*.71);
		base*=1.-.33*hair(gap(x+1.5,3.),.033)*inside;
	}else if(compound==5){
		base=mix(base,vec3(.14,.425,.65),hair(x,2.17)*.9);
		base=mix(base,vec3(.51,.63,.74),min(1.,.51*hair(x-4.1,1.9)+arrow*.68));
		base=mix(base,white,hair(x-2.27,.063));
	}else if(mill){
		vec3 tint=sector==6?vec3(.982,.843,.678):vec3(1.,1.037,1.103);
		vec3 floor_plate=slabs.rgb*tint*(.94+.121*gr.b);
		float side=hair(border-1.026,1.14)*bound;
		float crosscut=gap(y+.324*border,5.57);
		float finger=max(abs(crosscut)-.694+.086*border,border-3.85+.22*crosscut);
		float enamel=bound*(1.-smoothstep(-.032,.032,finger));
		base=mix(floor_plate,vec3(.318,.047,.021)*(.89+.214*gr.b),side);
		base=mix(base,vec3(.804,.636,.383)*(.78+.46*gr.b),enamel);
		base*=1.-.73*hair(finger,.04)*bound;
		high_gloss=max(.29*enamel,slabs.a);
	}else if(compound==6){
		// Interlocking chamfered sandstone tiles on the jungle floor.
		float cell=abs(fract(x/5.05)-.5);
		float ridge=hair(gap(x,5.05),.036);
		float saw=hair(gap(y-1.64*smoothstep(.22,.5,cell),5.41),.047);
		vec3 paving_stone=sector==6?vec3(.37,.258,.141):vec3(.38,.389,.326);
		base=mix(base,paving_stone*(.71+.49*gr.b),inside);
		base*=1.-.43*max(ridge,saw)*inside;
		float apron=hair(border-1.42,1.49)*bound;
		float crosscut=gap(y+.33*border,6.51);
		float inset=hair(crosscut,1.584);
		base=mix(base,mix(vec3(.831,.704,.538),vec3(.531,.063,.029),inset),apron);
		base*=1.-.411*max(apron*hair(abs(crosscut)-1.6,.044),hair(border-2.9,.029)*bound);
	}else if(compound==7){
		float edge_light=hair(x-4.2,.087)+hair(x-4.51,.017);
		base=mix(base,vec3(.166,.093,.027),inside);
		base=mix(base,vec3(.74,.53,.26),hair(gap(x,1.47),.028)*inside);
		light+=lamp.rgb*edge_light*1.24;
	}else if(compound==8){
		if(style==2) {
			float arrow_edge=abs(gap(y+x*.66,8.35));
			float shape=max(arrow_edge-1.26,max(x-4.39,.39-x));
			float outline=hair(shape,.096);
			base=mix(base,vec3(.006,.026,.153),inside*.94);
			base=mix(base,ink,outline*.91);
			base=mix(base,vec3(.084,.33,.79),max(hair(x,.21),hair(seam,.19)));
			light=ink*outline*.17+vec3(.009,.051,.172)*hair(x,.091);
			high_gloss=.87;
		} else {
			float dash=step(.51,fract((y+.76*x)/6.7));
			base=mix(base,ink,dash*hair(x-3.68,1.97)*.48);
			base=mix(base,white,hair(x-1.49,.082)+hair(x-5.86,.107));
		}
	}else if(quay){
		base=slabs.rgb*(.957+.121*gr.b);
		light=vec3(.007,.031,.062)*base;
	}else if(compound==9){
		float crossed=max(hair(gap(y+x,.63),.038),hair(gap(y-x,.63),.038));
		base=mix(base,mix(vec3(.043,.058,.082),vec3(.286,.308,.342),crossed),inside*.77);
	}
	if(sector==10 && compound==4){
		float way=hair(gap(y+.58*x,10.),1.46)*smoothstep(.28,.361,x)*inside;
		float grit_band=hair(gap(y,.23),.049);
		base=mix(base,vec3(.047,.062,.083),inside*.76);
		base=mix(base,vec3(.041,.61,.033),way*(.87-.24*grit_band));
		base=mix(base,white,spine);
		light+=vec3(.014,.381,.01)*way;
	}
	if(sector==10) {
		// Dark traction mat in the basalt chambers. On the banked
		// approaches the glass plates carry paired amber arrows.
		float fret = max(hair(gap(y,.79),.018),hair(gap(x,.6),.013));
		if(compound==0 || compound==1) {
			vec3 grip = vec3(.053,.068,.084)*(.82+.21*gr.b+.12*grain2.g);
			grip *= 1.-.181*fret;
			base = mix(base,grip,inside);
			float dash = step(.49,fract((y+.76*border)/7.6));
			float kerb = hair(border-1.81,1.08)*bound;
			base = mix(base,mix(white,vec3(.94,.219,.009),dash),kerb);
			base = mix(base,vec3(.89,.198,.013),hair(border-3.85,.94)*bound*dash);
			base = mix(base,white,spine);
		}
		if(compound==1 || (compound==2 && (y>3740. && y<4110.))) {
			float aim = hair(gap(y+abs(x-3.71)*.73,6.03),1.06);
			base = mix(base,vec3(.94,.247,.017),aim*hair(x-3.71,2.96)*inside*.74);
		}
	}
	if((sector==8 || sector==11) && (compound==1 || compound==8)){
		float u=abs(x-3.68);
		float etched=hair(gap(y+.58*u,7.12),1.29)*hair(u,2.34);
		float mold=max(hair(gap(y,7.12),.043),hair(x-6.57,.074));
		vec3 b=mix(vec3(.061,.208,.38),vec3(.226,.503,.631),gr.b);
		base=mix(base,b,inside*.93);
		base=mix(base,vec3(.93,.51,.041),etched*inside);
		base=mix(base,vec3(.047,.06,.105),mold);
		base=mix(base,vec3(.91,.42,.13),spine);
		high_gloss=.77;
	}
	if(sector==5){
		// Dark gritted approach, inset white ribs on the glazed road.
		// Leave the timing line and the approach to the loop clear.
		float pale=float(compound==1 || compound==2);
		float dark=float(compound==0 || compound==4);
		float curb=hair(border-1.42,1.311)*bound;
		float check=step(.49,fract((y+.47*border)/5.96));
		float tag=hair(border-3.54,.797)*bound*check;
		float shoulder_joint=hair(border-2.73,.039)*bound;
		float socket=hair(length(vec2(x,seam*1.72)),.621);
		float span=max(hair(seam,.193),max(socket,hair(x,.149)));
		float outline=hair(abs(seam)-.249,.025)*(1.-socket);
		vec3 baked=mix(vec3(.041,.052,.074),vec3(.113,.131,.153),.38*gr.b+.12*grain2.g);
		vec3 acrylic=mix(vec3(.341,.412,.466),vec3(.583,.635,.679),.38*gr.b+.43*grain2.r);
		baked*=1.-.31*hair(gap(x+1.5,3.),.023);
		acrylic=mix(acrylic,white,span*.95);
		acrylic*=1.-.61*outline;
		base=mix(base,baked,dark);
		base=mix(base,acrylic,pale);
		base=mix(base,white,spine);
		base=mix(base,mix(white,vec3(.938,.221,.013),check),curb);
		base=mix(base,vec3(.873,.191,.006),tag*dark*.77);
		base=mix(base,black,shoulder_joint*.72);
		high_gloss=mix(high_gloss,.842,pale);
		float flow=float((y>121. && y<158.) || (y>1038. && y<1097.) || (y>1328. && y<1392.)
																				|| (y>1831. && y<1888.) || (y>2482. && y<2531.) || (y>2835. && y<2905.)
																				|| (y>3261. && y<3387.) || (y>3971. && y<4056.) || (y>4148. && y<4329.) || (y>4390. && y<4495.));
		float segment=hair(gap(y+.58*x,.33),.116);
		float tread_flow=hair(gap(y+.58*x,6.23),1.039)*smoothstep(.24,.51,x)*inside;
		float phosphor=tread_flow*(.23+.77*segment)*flow;
		base=mix(base,vec3(.013,.473,.041),phosphor*.73);
		light+=vec3(.003,.71,.011)*phosphor*(.59+.37*gr.b);
	}
	if(sector==10){
		float dash=step(.49,fract((y+.76*border)/5.96));
		float kerb=hair(border-1.42,.84)*bound;
		base=mix(base,mix(white,vec3(.938,.221,.013),dash),kerb);
		if(compound==2){
			float ribs=hair(seam,.29);
			float track_mark=hair(x,1.07)*hair(gap(y+abs(x)*.69,6.51),1.23);
			base=mix(base,white,(.24+.61*ribs)*inside);
			base=mix(base,vec3(.95,.272,.016),track_mark*.724);
		}
	}
	if(sector==10){
		// Trackside glass above the acceleration lines in the paired wall rides.
		float curves=smoothstep(4755.,4794.,y)*(1.-smoothstep(5081.,5148.,y));
		float panel_t=curves*loop*smoothstep(8.9,14.7,x)*smoothstep(.59,1.67,border);
		if(curves>.0) {
			vec2 coords=vec2(x,y)*vec2(.046,.027);
			vec4 electro=texture(frost_lines,coords+vec2(.019,.007)*time);
			vec4 cloud=texture(fields,coords*.62+vec2(.015,-.029)*time);
			float veins=smoothstep(.29,.83,electro.b+.256*cloud.b)*(.64+.36*grain.g);
			float gap_y=hair(gap(y+1.79,11.27),.118);
			float grid=max(hair(gap(x+1.98,5.336),.071),gap_y);
			float trace=.183*hair(gap(x+2.17,5.336),.061);
			vec3 charge=mix(vec3(.029,.032,.218),vec3(.445,.605,.976),veins+.17*cloud.g);
			vec3 ice_blue=mix(charge,vec3(.038,.084,.173),grid);
			base=mix(base,ice_blue,panel_t);
			light+=panel_t*(charge*(.128+1.25*veins*veins)+vec3(.376,.62,1.284)*trace);
			high_gloss=max(high_gloss,panel_t);
		}
		float traction=smoothstep(5088.,5138.,y)*(1.-smoothstep(5252.,5262.,y));
		float way=hair(gap(y+.58*x,10.),1.46)*smoothstep(.28,.361,x)*inside*traction;
		float grit_band=hair(gap(y,.23),.049);
		base=mix(base,vec3(.027,.646,.022),way*(.87-.439*grit_band));
		light+=vec3(.012,.471,.009)*way;
	}
	float orbital_window=.0;
	float orbital_arrow=.0;
	if(style==2){
		float garden=sector==2 ? smoothstep(1439.,1456.,y)*(1.-smoothstep(1577.,1591.,y)):
			smoothstep(374.,387.,y)*(1.-smoothstep(524.,535.,y));
		float deep=sector==2 ? smoothstep(547.,568.,y)*(1.-smoothstep(923.,944.,y)) : .0;
		float descent=sector==2 ? smoothstep(297.,361.,y)*(1.-smoothstep(456.,491.,y)) : .0;
		float fade_in=sector==2 ? 1.-smoothstep(155.,217.,y) : .0;
		float head=hair(gap(y+x*.66,6.31),1.346);
		float joint=hair(gap(y,9.467),.132);
		float middle=hair(x,4.32)*smoothstep(.116,.219,x);
		float flank=hair(border-2.04,1.261)*step(.46,fract((y+.47*border)/5.89));
		float marking=max(middle*head,flank*bound);
		float pigment=max(max(garden,deep*.721),fade_in*.63);
		vec3 paint=mix(vec3(.884,.781,.013),vec3(.118,.918,.023),pigment);
		paint=mix(paint,vec3(.064,.526,.011),descent);
		vec3 resin_blue=mix(vec3(.011,.057,.362),vec3(.023,.126,.39),.72*gr.b+.23*grain.b);
		float track_tape=max(hair(x,.172),joint);
		float molding=hair(gap(x+1.31,2.77),.022);
		float spec=step(.992,lines.r+.19*grain.g);
		resin_blue*=.61+.413*gr.b+.203*grain.r+.074*grain2.g;
		resin_blue+=.045*spec;
		if(compound!=8 || garden>.04 && sector==2){
			base=mix(resin_blue,paint,marking);
			if(sector==2){
				// Green running lights on a dark glass bed, shaded side bands.
				vec3 glaze=mix(vec3(.006,.041,.087),vec3(.017,.639,.004),marking*(.281+.719*middle));
				base=mix(base,glaze,garden);
			}
			base*=1.-.41*molding;
			base=mix(base,vec3(.057,.287,.506),.827*track_tape);
			base=mix(base,vec3(.009,.026,.13),hair(x-4.77,.029));
			light=paint*(.036+.211*garden*middle+.028*deep)*marking+vec3(.0,.047,.19)*track_tape;
			orbital_arrow=marking;
			high_gloss=max(high_gloss,.51);
		}
		if(sector==2 && y>219. && y<528. && p.x<0.) {
			float panel_t=loop*smoothstep(9.7,14.4,x);
			float joint_x=hair(gap(x-12.,5.42),.125);
			float rib=max(joint_x,hair(gap(y-8.8,11.44),.151));
			vec3 ceramic=mix(vec3(.009,.096,.421),vec3(.035,.26,.602),grain.g*.83);
			orbital_window=smoothstep(295.,301.,y)*(1.-smoothstep(421.,425.,y))*panel_t;
			vec2 coords=vec2(x*.059,y*.041);
			vec4 space=texture(frost_lines,coords+vec2(.004,.021)*time);
			vec4 charge=texture(fields,coords*.53+vec2(-.008,.026)*time);
			float plasma=smoothstep(.35,.91,space.b+.32*charge.g)*(.71+.31*gr.r);
			vec3 blue=mix(ceramic,vec3(.026,.017,.189),orbital_window);
			blue=mix(blue,vec3(.324,.61,.812),rib*.81);
			float tip=y+abs(x-25.3)*.597;
			float bands=max(hair(tip-269.,2.81),hair(tip-283.,2.81));
			float signal=max(bands,hair(tip-438.,2.81))*hair(x-25.3,10.26);
			float top=hair(border-1.11,.61);
			base=mix(base,blue,panel_t);
			base=mix(base,vec3(.009,.117,.459),top*panel_t);
			light+=panel_t*vec3(.006,.154,.53)*(.29+.52*rib);
			light+=panel_t*signal*vec3(.009,.82,1.74);
			light+=orbital_window*vec3(.183,.264,.865)*plasma;
			float skirt=hair(x-13.784,1.563)*loop*step(292.,y)*step(y,444.);
			float gasket=max(hair(abs(x-13.784)-1.44,.123),hair(gap(y-292.,6.08),.097));
			vec3 pad=mix(vec3(.912,.744,.009),vec3(.093,.17,.242),gasket);
			base=mix(base,pad,skirt);
			light=mix(light,pad*.368,skirt);
		}
	}
	if(sector==7 || sector==12){
		vec3 shoulder=sector==7?vec3(.017,.065,.132):vec3(.017,.176,.173);
		float run=hair(x-.17,.057);
		float lane=hair(x,.259);
		float aqua=sector==12 && y>96. && y<520.?1.:.0;
		float sill=bound*(1.-smoothstep(2.23,2.34,border));
		if(sector==7 && compound!=1) {
			float angle=hair(gap(y+border*.81,7.17),1.71);
			sill*=.36+.64*angle;
		}
		vec3 deck=mix(vec3(.125,.169,.217),vec3(.071,.117,.127),aqua);
		float slat=max(hair(gap(y,7.),.099),lane);
		vec3 body=mix(deck,vec3(.036,.054,.072),slat);
		body=mix(body,white,run*.55);
		float std_panel=float(compound==0 || compound==1);
		base=mix(base,body,std_panel*.83);
		if(!quay)base=mix(base,shoulder,sill*.94);
		high_gloss=max(high_gloss,.59+.38*aqua);
		light*=.56;
		if(sector==7 && y>1820. && y<2700.){
			// Abyss Run's two turns ride on ceramic plates. Sawteeth at the
			// shoulders run the full length of the launch and recovery decks.
			float drum=smoothstep(1820.,1853.,y)*(1.-smoothstep(2631.,2663.,y));
			float dash=abs(gap(y+border*.814,7.166));
			float tooth=1.-smoothstep(1.471,1.543,dash);
			float pad=1.-smoothstep(4.911,4.994,border);
			float lip=max(hair(dash-1.621,.08)*pad,hair(border-5.027,.073)*tooth);
			float flank=max(pad*tooth,hair(border,1.082));
			vec3 ceramic=vec3(.297,.341,.389)*(.832+.124*gr.r+.192*grain.g);
			float groove=max(hair(gap(y,7.166),.031),hair(gap(x+1.74,3.54),.039));
			vec3 edge_mix=mix(ceramic,vec3(.013,.079,.153),flank);
			edge_mix=mix(edge_mix,white*1.14,lip);
			edge_mix*=1.-.295*groove;
			base=mix(base,edge_mix,drum);
			light=mix(light,vec3(.049,.087,.11)*edge_mix+vec3(.023,.051,.096)*lip,drum);
			high_gloss=max(high_gloss,.758*drum);
		}
		if(sector==12){
			float bar=.74+.25*cos(y*.026-time*1.7+x*.72);
			float wave=texture(wear,vec2(y*.022+time*.02,x*.1)).b;
			light+=vec3(.0,.116,.15)*bar*wave*aqua*(1.-slat);
		}
	}
	if(sector==9 || sector==13) {
		// Silver aluminium lock strips divide the glass panes. The pearl
		// resin and machined ice use different roughness and edge paint.
		float snowy=float(sector==9 && (compound==1 || y>grid_line.x-152.));
		float crystal=float(compound==1 || compound==2 || snowy>.5);
		float strip=hair(border-1.09,1.15)*bound;
		float chase=hair(border-3.024,.81)*bound;
		float diagonal=step(.51,fract((y+.76*border)/7.02));
		float bead=hair(border-2.23,.041)*bound;
		float rail_corner=max(strip,chase*diagonal*.79);
		float clamp_dist=min(x,abs(seam));
		float silver=hair(clamp_dist,.174);
		float shell=hair(clamp_dist-.218,.032);
		float spine_groove=hair(clamp_dist,.034);
		float pin=length(vec2(x,seam));
		float washer=hair(pin,.416);
		float hole=hair(pin-.323,.032);
		float badge=hair(length(vec2(x-.171,abs(seam)-.171)),.048);
		float slot=hair(gap(x,.186),.036)*hair(abs(seam)-.419,.173);
		float thread=hair(x-5.67-.421*max(0.,2.8-abs(seam)),.028);
		float strut=max(hair(seam,.061),thread);
		float facing=hair(gap(y+x*.66,11.97),1.31)*smoothstep(3.64,6.,x);
		float rims=exp(-border*.443);
		vec4 line_ice=texture(frost_lines,p*vec2(.039,.032)+grain2.rg*.022);
		float ridge=smoothstep(.35,.8,line_ice.b);
		float film=smoothstep(.4,.83,.44*line_ice.a+.36*grain.g+.33*rims+.113*ridge);
		vec3 scuff=mix(vec3(.281,.32,.373),vec3(.513,.55,.609),.56*grain2.g+.42*gr.b);
		polar=crystal;
		frosting_film=film;
		frost_pitch=(line_ice.rg-.5)*(.02+.057*ridge);
		vec3 clear=mix(vec3(.036,.073,.136),vec3(.126,.243,.401),.63*grain.b+.27*line_ice.a);
		clear=mix(clear,white,.471*facing*float(compound==1)+film*.21+ridge*.086);
		vec3 alloy=mix(vec3(.196,.238,.297),vec3(.53,.653,.745),gr.b);
		float cast=hair(gap(y-x*.64,6.),.022);
		scuff=mix(scuff,vec3(.139,.168,.218),strut);
		scuff=mix(scuff,black,slot*.68+cast*.041);
		// Keep metal off the width of the orange and white kerb.
		vec3 panel_ice=mix(clear,alloy,max(washer,silver));
		panel_ice=mix(panel_ice,black,max(max(shell,spine_groove*(1.-washer)),max(hole,badge))*.886);
		vec3 blade=mix(vec3(.99,.201,.008),vec3(.248,.282,.374),snowy);
		vec3 plain=mix(vec3(.81,.824,.856),vec3(.723,.789,.835),snowy);
		vec3 guide=mix(plain,blade,diagonal);
		if(compound!=9){
			base=mix(scuff,panel_ice,crystal);
			base=mix(base,guide,rail_corner);
			base=mix(base,black,bead*.69);
			light=vec3(.018,.087,.194)*rims+.104*guide*rail_corner;
			light+=hair(border-1.32,.018)*vec3(.46,.79,1.)*bound;
			high_gloss=mix(.19,.89,crystal);
			stained_glass=max(max(rail_corner,washer),max(silver,shell));
		}
	}
	if(style==0 && compound==0){
		// The dark smoked polycarbonate is clamped between blue inlays.
		// Through the canyon bends the marked strips move to the outside.
		float outside=smoothstep(997.,1013.,y)*(1.-smoothstep(1627.,1641.,y));
		float band=mix(1.81,7.73,outside);
		float stripe_plate=hair(x-band,1.48);
		float inlay=hair(x-band,.326);
		float frost=hair(gap(y+x*.71,12.),1.79)*smoothstep(.79,1.32,x);
		float arc=length(vec2(x,seam));
		float lock=hair(arc-.471,.043);
		float cap=hair(arc,.472);
		float crossing=hair(seam,.232);
		float collar=max(crossing,hair(x,.241));
		float metal=max(collar,max(inlay,cap));
		float step_gap=hair(abs(seam)-.239,.028);
		float joint=max(max(step_gap,hair(x-.243,.024))*(1.-cap),lock);
		float pins=hair(x,.122)*hair(abs(seam)-2.01,.192);
		vec3 blue=vec3(.018,.343,.654);
		vec3 alloy=mix(vec3(.223,.279,.353),vec3(.578,.658,.734),stripe_plate);
		alloy=mix(alloy,white,.245*frost);
		alloy=mix(alloy,vec3(.572,.628,.684),collar);
		alloy=mix(alloy,blue,inlay*.98);
		alloy=mix(alloy,vec3(.028,.046,.078),joint*.91);
		alloy=mix(alloy,vec3(.018,.065,.123),hair(x,.044)*.76);
		alloy=mix(alloy,vec3(.039,.196,.358),hair(seam,.046)*.76);
		alloy=mix(alloy,vec3(.418,.471,.492),cap*(1.-lock));
		alloy=mix(alloy,black,pins*.73);
		float studs=hair(length(vec2(x,abs(seam)-2.01))-.061,.028);
		alloy=mix(alloy,white,studs);
		float bevels=max(hair(arc-.417,.017),hair(x-band-.36,.024));
		base=mix(alloy,white,bevels*.81);
		light+=blue*(.126*inlay+.195*bevels+.11*crossing);
		stained_glass=max(max(metal,joint),stripe_plate*.61+frost*.18);
		high_gloss=.55+.35*metal;
	}
	float wall_energy=0.;
	if(style==6 && (compound==2 || compound==0)){
		// Purple composite panel and long, satin enamel arrows from the loop
		// and the two levels of the treetop fork. The shoulder stays neutral.
		float point=gap(y+.76*x,8.52);
		float core=hair(x,6.16);
		float head=hair(point,1.463);
		float bevel=hair(abs(point)-1.497,.041);
		float rim=hair(x-6.264,.131);
		float seal=max(hair(x-6.412,.041),hair(x-6.099,.044));
		float slates=hair(gap(y+3.*step(8.,x),6.),.028);
		vec3 outer=mix(vec3(.231,.213,.169),vec3(.369,.328,.271),grain2.g);
		vec3 ground=vec3(.119,.053,.141)*(.82+.34*grain.r);
		vec3 pink=vec3(.524,.087,.194)*(.76+.4*lines.b);
		vec3 print_strip=mix(ground,pink,head*.95);
		print_strip=mix(print_strip,black,bevel*.84);
		base=mix(outer,print_strip,core);
		base=mix(base,vec3(.429,.418,.329),rim);
		base=mix(base,black,seal*.72+slates*.32);
		base*=.88+.261*gr.b;
		light=vec3(.193,.011,.044)*head*core*(loop*.66+.1);
		high_gloss=.53+.24*head*core;
		if(sector==6 && y>4180. && y<4598.){
			float lining=loop*smoothstep(8.36,13.07,x);
			float lift=smoothstep(4304.,4328.,y)*(1.-smoothstep(4441.,4465.,y));
			vec2 panel_uv=vec2(x*.081,y*.061);
			vec4 pulse=texture(frost_lines,panel_uv*.433+vec2(.085,.012)*time);
			vec4 haze=texture(fields,panel_uv*.531+vec2(.042,-.067)*time);
			float ice_line=smoothstep(.35,.91,pulse.b+.314*haze.b);
			float tile=max(hair(gap(x+1.79,4.52),.104),hair(gap(y+2.42,6.52),.104));
			float rivet=hair(length(vec2(gap(x+1.79,4.52),gap(y+2.42,6.52))),.294);
			float band=cos(.631*y-2.87*time+.47*haze.r+sin(x*.481));
			float power=clamp(ice_line*.683+.25*haze.g+.12*band+.27*tile,0.,1.);
			vec3 blue=mix(vec3(.016,.108,.484),vec3(.474,.774,.982),power);
			base=mix(base,vec3(.034,.061,.084),lining);
			base=mix(base,mix(blue,vec3(.134,.197,.26),rivet),lining*lift);
			light+=lining*lift*blue*(.07+1.52*power*power+tile*.33)*(1.-rivet);
			wall_energy=lift*lining*(1.-.86*max(tile,rivet));
			high_gloss=max(high_gloss,lining*.89);
		}
	}
	if(style==0 && compound==5){
		float lane=hair(x,2.01);
		float vane=hair(gap(y+.81*x,6.72),1.16)*hair(x,4.14);
		base=mix(vec3(.334,.373,.415),vec3(.46,.547,.601),road);
		base=mix(base,vec3(.009,.294,.622),lane);
		base=mix(base,white,vane*.943);
		base=mix(base,black,hair(x-4.16,.031)+.31*spine);
		high_gloss=.37;
	}
	float join=smoothstep(.04,.79,COLOR.b);
	float mask=join*(1.-bound*(1.-smoothstep(2.26,3.8,border)));
	// Paint is reserved for the assigned lanes, the wide merge has a
	// continuous textured traction bed with no crossing guide patterns.
	base=mix(base, mix(resin.rgb,vec3(.124,.143,.176),.54),mask);
	light*=1.-mask;
	if(sector==8 || sector==11){
		// Stone panels continue through a junction. Keep pigment out
		// of the crossing lanes, so the two decks read as a single piece.
		float stone=hair(gap(y,4.31),.027);
		vec3 slab=mix(vec3(.205,.198,.194),vec3(.418,.375,.327),gr.b);
		base=mix(base,slab*(1.-stone*.31),mask*.91);
	}
	float outer = (1.-smoothstep(.75,.79,border))*bound;
	base = mix(base,black,.47*outer);
	base = mix(base,white,max(hair(border-1.17,.064),hair(border-1.33,.019))*bound);
	light += lamp.rgb*bound*(hair(border-.61,.041)+.16*exp(-border*2.4));
	float occlusion = 1.-bound*.36*exp(-border*2.9);
	float dirt = ycut*.54+groove*.4*bound+bolt*.73*bound+seam_side*.36+outer*knurl*.32;
	// Shallow longitudinal mould seam with a highlight on one lip
	// and shadow on the other. The gap stays readable against the rail.
	float lip=border-1.54;
	float bead=bound*(hair(lip-.031,.025)-hair(lip+.031,.027));
	base *= paving*occlusion*(1.-.077*tire-.18*tyre_patch)*clamp(1.-dirt,.065,1.);
	base *= 1.+.23*bead;
	base += .017*max(0.,bead);
	base = mix(vec3(.041,.059,.11),base, .92+.08*fade);
	// Start and finish timing strip, beneath the gantry.
	float chequer = step(1.,mod(floor(x/.69)+floor(y/.69),2.));
	if(y<2.1){
		base=mix(black,white,chequer)*paving;
		base=mix(base,ink,hair(y-2.065,.047));
	}
	// Each car has its own chevron at the measured starting station.
	// Fade all six markers away after the launch so they cannot be
	// mistaken for permanent turbo pads on later laps.
	float grid_print = 0.;
	if(grid_power>0. && y>grid_line.x-104.){
		float back=(grid_line.x-y)/max(.01,grid_line.y)-8.;
		float row=clamp(round(back/12.25),0.,5.);
		float u=abs(p.x-mix(-4.08,4.08,mod(row,2.)));
		float v=back-12.25*row;
		float radius=max(u-1.8,abs(v)-4.18);
		float trim=hair(radius,.077);
		float lid=1.-smoothstep(-.037,.018,radius);
		float run=hair(gap(v-.752*u+time*2.7,2.34),.425);
		float envelope=1.-smoothstep(1.379,1.72,u);
		float tape=clamp(hair(u-1.569,.035)+hair(u-1.475,.018),0.,1.);
		float fibre=.35*hair(gap(u,.119),.031);
		vec3 ink_pad=mix(vec3(.87,.133,.003),vec3(.992,.397,.007),envelope);
		vec3 paint=mix(ink_pad,vec3(1.,.844,.349),run*envelope*.92);
		grid_print=max(lid,trim)*grid_power;
		base=mix(base,mix(paint,vec3(.013,.031,.047),trim),grid_print);
		light+=grid_power*(lid*((.49+.76*run*envelope)*(1.-fibre)*paint+.69*tape)+trim*ink_pad*.16);
		high_gloss=max(high_gloss,.71*grid_print);
	}
	// Frozen runoff is a thin coating above the mould marks. Alpha is
	// entirely local to this road. A shelf above this one stays dry.
	float frozen=0.;
	float hoar=0.;
	vec2 crust_normal=vec2(0.);
	if(icy){
		vec2 chart=vec2(.5+p.x*ice_scale,UV2.y-2.);
		float level=texture(ice_pools,chart).r;
		float aa=clamp(.61*fwidth(level),.007,.215);
		vec3 fractal=texture(fields,vec2(p.x*.47+y*.29,y*.51-p.x*.17)).rbg;
		float speck=mix(fractal.g,fractal.b,.47)+.4*(fractal.r-.5);
		float wet=level+.125*(speck-.5)+.043*(lines.b-.5);
		frozen=smoothstep(.486-aa,.514+aa,wet);
		// Meltwater darkens the lower edge. Hard rime breaks into
		// little fingers between bare glass and the slushy outer lip.
		float fringe=smoothstep(.247,.489,wet)*(1.-frozen);
		float scallops=clamp(.34*grain.r+.49*speck+.38*lines.r,.0,1.);
		float edge=smoothstep(.423-aa,.492,wet)*(1.-smoothstep(.505,.539+.18*scallops+aa,wet));
		float crust=smoothstep(.38,.61,scallops)*smoothstep(.32,.54,wet)*(1.-smoothstep(.57,.84,wet));
		float specks=smoothstep(.646,.796,speck)*(1.-smoothstep(.037,.29,abs(.5-wet)));
		edge=clamp(edge*(.19+.44*scallops)+.33*crust+.66*specks,.0,.93);
		vec2 run=vec2(p.x*1.12,y)+.48*grain.rg+.092*lines.ba;
		vec2 scan=run*.041;
		vec3 sheet=texture(plate_enamel,scan).rgb;
		vec2 planes=texture(plate_stamp,scan).rg-.5;
		vec4 crack=texture(frost_lines,vec2(-run.y,run.x)*.063);
		float ridge=smoothstep(.34,.77,crack.b);
		float fissure=smoothstep(.48,.91,sheet.g);
		float dust=smoothstep(.53,.87,crack.a*.56+.41*grain.b+.19*lines.b);
		hoar=clamp(.34*dust+.42*fissure+.36*edge,.0,1.);
		float blue=clamp(.41*grain.g+.47*sheet.b+.15*crack.a,.0,1.);
		vec3 waterglass=mix(vec3(.006,.135,.316),vec3(.118,.662,.86),blue);
		vec3 milk=vec3(.706,.948,1.);
		waterglass=mix(waterglass,milk,clamp(fissure*.63+ridge*.25+.22*dust,.0,.87));
		// Steel joints show through the thinner parts of the ice. Let
		// a sliver of wet road break up the contact with the dry deck.
		float thickness=.59+.324*smoothstep(.5,.887,wet);
		base=mix(base,base*vec3(.41,.59,.65),fringe*(.82+.18*gr.b));
		base=mix(base,waterglass,thickness*frozen);
		base=mix(base,milk,edge*(.43+.4*lines.r+.12*crack.a));
		light=mix(light,vec3(.009,.051,.081)+vec3(.02,.052,.054)*hoar,frozen);
		light+=edge*vec3(.068,.167,.236);
		crust_normal=planes*(.31+.52*fissure)+(crack.rg-.5)*(.042+.088*ridge);
	}
	// Ceramic grip inserts beside the driving line on paired exit bends.
	// Filter narrow tread across the pixel footprint and fade at joins.
	if(textured_arc){
		float finish = grip_lip ? bound : clamp(-8.-UV2.y,0.,1.);
		float inset = border-1.42;
		float trim_band = hair(inset,.40);
		float cuts = hair(gap(y+inset*.53,1.14),.292);
		float rim = hair(abs(inset)-.505,.045);
		base = mix(base,mix(vec3(.032,.068,.084),vec3(.146,.273,.307),cuts),trim_band*finish);
		base = mix(base,vec3(.43,.88,.86),rim*finish);
		light += vec3(.026,.255,.261)*rim*finish;
	}
	float rise = smoothstep(.005,.051,abs(ramp));
	if(rise>0.){
		float z=y-x*.773-time*2.7;
		if(sector==3) z=y+.815*abs(x-5.01)-time*2.7;
		float teeth = hair(gap(z,7.6),1.294);
		float led = hair(gap(z-2.21,7.6),.046);
		if(sector==3)teeth*=1.-smoothstep(4.53,4.76,abs(x-5.01));
		float grid = hair(gap(x,.243),.016)*.4+hair(gap(y,.422),.016)*.32;
		// Channels of light run lengthwise beneath the translucent blue
		// chevrons. Keep the centre lit through the final few ramp panels.
		float track=gap(x,.553);
		float channel=hair(track,.138)*.45+.55*hair(track,.081);
		float edge_lit=hair(gap(x,.13825),.014);
		float pulse=pow(.5+.5*cos(y*.68-16.5*time+x*.265),3.);
		float scattering=hair(gap(z,7.6),2.01)*.51+hair(gap(z,7.6),1.61)*.49;
		float near_mask=1.-smoothstep(.072,.38,fwidth(x));
		vec3 led_blue=vec3(.015,.081,1.162)*(1.+channel*1.146+edge_lit*.226+pulse*.147);
		vec3 lit=led_blue*(.612+.624*near_mask)+vec3(.072,.138,.416)*scattering;
		lit+=vec3(.794,1.208,1.52)*teeth+vec3(.081,.39,.937)*led;
		if(sector==1 || sector==3){
			lit=vec3(.004,.031,.913)*(.71+channel*.53)+vec3(.007,.062,.36)*scattering;
			lit+=vec3(.184,.344,.873)*teeth+vec3(.042,.136,.48)*led;
		}
		if(sector==10 || sector==5){
			lit=vec3(.001,.074,.88)*(1.+channel*.88)+vec3(.003,.149,.369)*scattering;
			lit+=vec3(.009,.98,1.56)*teeth+vec3(.073,.37,1.01)*led;
		}
		base=mix(base,mix(vec3(.012,.065,.537),vec3(.411,.702,.973),teeth),rise);
		light=mix(light,lit*(1.-grid*.256),rise);
		high_gloss=max(high_gloss,rise*.89);
		if(induction_lip){
			// A second pair of narrow, cool-white runners. Retain the
			// violet cue and the original arrow colour for automatic lips.
			float wire = hair(abs(x-3.57)-.18,.071);
			light += vec3(.68,1.42,1.52)*wire*rise*(1.-teeth*.53);
		}
		if(ramp<0.){
			// A violet double guide marks automatic long jumps.
			float wings=hair(x-4.17,2.38)+hair(x-7.12,.21);
			light+=vec3(1.379,.023,.34)*(wings+.38)*rise*(1.-teeth*.71);
			base+=vec3(.33,.0,.16)*rise;
		}
	}
	float cut = pressed ? 0. : hair(seam-.021,.019)-hair(seam+.021,.019);
	float contact=shade_at(world_pos,CAMERA_VISIBLE_LAYERS);
	ALBEDO = base*(1.-contact);
	float satin=.261+.14*gr.a+.046*tire+.22*dirt-.074*wetness-.044*high_gloss-.61*shine;
	ROUGHNESS = clamp(satin+.083*tyre_patch+near_bed*(.082*(scatter.g-.69)-.057*bed_value),.198,.69);
	METALLIC = style==3?.23:.091;
	if(style==0) METALLIC=.23+.17*high_gloss;
	if(pressed){
		ROUGHNESS=mix(ROUGHNESS,scatter.g,.76);
		METALLIC=mix(METALLIC,.76,scatter.b);
	}
	SPECULAR = .54*(1.-contact);
	CLEARCOAT = (.46+wetness*.24+.112*high_gloss)*(1.-contact);
	CLEARCOAT_ROUGHNESS = .201+.10*gr.a+.076*tire;
	AO = occlusion*(1.-.78*contact);
	EMISSION = light*(1.-.88*contact);
	vec2 skin=(gr.rg-.5)*.24+grit_xy*(pressed?.86:bed_tile.z*.44*near_bed);
	vec2 lip_slope=vec2((.112*bead+.037*groove)*sign(p.x),cut*.114);
	NORMAL_MAP = vec3(vec2(.5)+skin+lip_slope,1.);
	if(sector==12){
		float wet_surface=smoothstep(-29.,-23.,world_pos.y);
		SPECULAR*=1.-.255*wet_surface;
		CLEARCOAT*=1.-.175*wet_surface;
		ROUGHNESS+=.037*wet_surface;
	}
	if(sector==7 || sector==12){
		// Scattering widens direct highlights under water. Apply it in
		// world space so the upper and lower split views share one sun.
		float depth=smoothstep(.71,51.,(sector==7?-11.:-28.)-world_pos.y);
		float surface=1.-depth;
		SPECULAR*=.128+.872*surface;
		CLEARCOAT*=.076+.924*surface;
		CLEARCOAT_ROUGHNESS+=.419*depth;
		METALLIC*=1.-.69*depth;
		ROUGHNESS=mix(ROUGHNESS,.492+.119*ROUGHNESS,depth);
	}
	float clear_ice = polar*(1.-stained_glass)*(1.-grid_print);
	if(clear_ice>.001){
		ROUGHNESS=mix(ROUGHNESS,.128+.142*gr.a+.068*tire+.16*frosting_film,clear_ice);
		METALLIC=mix(METALLIC,.34,clear_ice);
		CLEARCOAT=mix(CLEARCOAT,.84*(1.-contact),clear_ice);
		CLEARCOAT_ROUGHNESS=mix(CLEARCOAT_ROUGHNESS,.12+.17*gr.a,clear_ice);
		NORMAL_MAP.xy=mix(NORMAL_MAP.xy,.5+(gr.rg-.5)*.177+frost_pitch,clear_ice);
	}
	// A wide light streak on the low sun courses should still show the
	// painted edge of the road. Keep the environment reflection in focus
	// and spread the direct solar lobe on the top coating independently.
	float sheen=ROUGHNESS;
	if(sector==6 || sector==9 || sector==12 || sector==13){
		float haze=sector==12?smoothstep(-32.,-21.,world_pos.y):1.;
		float frost=(sector==9 || sector==13)?1.:0.;
		SPECULAR*=1.-.24*haze;
		CLEARCOAT*=1.-.29*haze;
		CLEARCOAT_ROUGHNESS+=haze*(.142+frost*.06);
		ROUGHNESS=mix(ROUGHNESS,max(.365-.072*frost,ROUGHNESS+.047),haze);
	}
	if(icy){
		ROUGHNESS=mix(ROUGHNESS,.097+.21*hoar+.046*gr.a,frozen);
		METALLIC=mix(METALLIC,.12,frozen);
		CLEARCOAT=mix(CLEARCOAT,.84*(1.-contact),frozen);
		CLEARCOAT_ROUGHNESS=mix(CLEARCOAT_ROUGHNESS,.105+.19*hoar,frozen);
		NORMAL_MAP.xy=mix(NORMAL_MAP.xy,vec2(.5)+crust_normal,frozen);
		AO=mix(AO,1.-.78*contact,frozen*.71);
		sheen=ROUGHNESS;
	}
	RADIANCE=vec4(0.);
	if(surveyed && photo_line.w>=1. && length(VERTEX)<177.){
		float separation=length(VERTEX);
		vec2 slope=NORMAL_MAP.xy*2.-1.;
		vec3 n=normalize(NORMAL+.57*(TANGENT*slope.x+BINORMAL*slope.y));
		vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
		float facing=1.-clamp(abs(dot(n,VIEW)),.0,1.);
		float local_room=(sector==4 || sector==7 || sector==12)?37.:55.;
		if(sector==7 || sector==12) sheen-=.176*smoothstep(.71,51.,(sector==7?-11.:-28.)-world_pos.y);
		// The light field contains angular filters at each roughness,
		// including the fold at the bottom of the hemisphere.
		float mip=clamp(sheen*7.82-.364+.71*smoothstep(18.,122.,separation),.08,4.82);
		vec3 env=around(world_pos,y,ray,local_room,mip);
		float attenuation=(1.-contact)*(1.-smoothstep(102.,175.,separation));
		float glaze=mix(.64+.21*high_gloss,.93,clear_ice);
		RADIANCE=vec4(env*2.17,glaze*attenuation);
		float coat=(.019+.061*wetness+.048*high_gloss)*(.32+1.69*facing*facing);
		coat=mix(coat,.134+.34*facing*facing,clear_ice);
		EMISSION+=env*(coat*attenuation);
	}
	#ifdef GLAZED
		float frame = max(outer,max(hair(x,.173),1.-smoothstep(2.5,2.56,border)));
		float support = hair(seam,.127);
		float frosting = compound==2 ? .739 : (compound==3?.811:.898);
		float marking = compound==1 ? arrow*.77 : .0;
		if(style==0){
			float horizon=1.-clamp(abs(dot(NORMAL,VIEW)),.0,1.);
			frosting=.298+.493*horizon*horizon;
			marking=stained_glass;
			frame=max(hair(x,.175),1.-smoothstep(1.57,1.66,border));
			support=0.;
		}
		if(style==1){
			float horizon=1.-clamp(abs(dot(NORMAL,VIEW)),.0,1.);
			frosting = .164+.475*horizon*horizon;
			marking = stained_glass;
			support = .0;
			frame=max(hair(x,.177),1.-smoothstep(3.14,3.26,border));
		}
		if(sector==7 || sector==12){
			float reflectivity=pow(1.-clamp(abs(dot(NORMAL,VIEW)),.0,1.),2.);
			frosting=(sector==7?.312:.608)+reflectivity*.21;
			if(sector==7 && y>130. && y<525.) {
				marking=.074;
				EMISSION+=vec3(.041,.125,.179)*(.57+gr.a*.31)*(1.-contact);
			}
			frame=max(hair(x,.169),1.-smoothstep(1.81,1.91,border));
			support*=.46;
		}
		if(style==2) {
			frosting = compound==8 ? .339 : .907;
			frosting=mix(frosting,.46,orbital_window);
			marking=orbital_arrow;
			if(sector==4){
				float canopy=smoothstep(357.,375.,y)*(1.-smoothstep(530.,550.,y));
				float rim=1.-clamp(abs(dot(NORMAL,VIEW)),.0,1.);
				frosting=mix(frosting,.453+.292*rim*rim,canopy);
			}
			if(compound==8) marking=max(marking,hair(max(abs(gap(y+x*.66,8.35))-1.26,max(x-4.39,.39-x)),.096));
		}
		if(sector==5 && (compound==1 || compound==2)){
			frame=max(hair(x,.164),1.-smoothstep(2.42,2.51,border));
			float lava_pool=float(y>=4425. && y<4710.);
			support=0.;
			float horizon=1.-clamp(abs(dot(NORMAL,VIEW)),.0,1.);
			frosting=mix(.492,.341,lava_pool)+.347*horizon*horizon;
			marking=max(hair(seam,.184),hair(length(vec2(x,seam*1.72)),.632));
		}
		if(sector==6 && compound==2 && y>4180. && y<4598.){
			frosting=.997-.586*wall_energy;
			frame=1.-smoothstep(.6,1.3,border);
			support=0.;
		}
		marking=max(marking,grid_print);
		ALPHA = mix(frosting,.997,clamp(max(join,max(max(rise,marking),max(frame,support))),0.,1.));
		ALPHA = mix(ALPHA,.997,contact);
		if(gallery_count>0){
			vec3 delta=world_pos-CAMERA_POSITION_WORLD;
			if(dot(delta,delta)>625.){
				for(int j=0;j<gallery_count;j++)
					ALPHA*=1.-through_cloud(delta,CAMERA_POSITION_WORLD,gallery_entry[j],gallery_span[j]);
			}
		}
		ALBEDO = mix(ALBEDO,vec3(.114,.162,.213)*(1.-contact),clamp(support,0.,1.));
	#endif
}
