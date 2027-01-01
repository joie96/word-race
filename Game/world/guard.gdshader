shader_type spatial;
uniform vec4 trim_tile = vec4(0.);
uniform sampler2D trim_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D trim_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D trim_arm : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform vec4 lamp : source_color;
uniform vec4 resin : source_color;
uniform sampler2D wear : repeat_enable,filter_linear_mipmap_anisotropic;
uniform float time = 0.;
uniform int style;
uniform int sector;

#include "sightline.gdshaderinc"

varying flat int underdeck;

void vertex(){
	// Includes the triangular backing at splits. Rail lips and launch
	// end caps use different profile coordinates in RoadMesh.
	underdeck=int(COLOR.r+COLOR.g<.001 && abs(UV.x+1.12)<.001);
}

void fragment(){
	if(blocks_car(VERTEX,CAMERA_POSITION_WORLD,FRAGCOORD.xy,true)) discard;
	float y = UV.y;
	float z = UV.x;
	vec4 gr = texture(wear,UV*vec2(.31,.28));
	float s = abs(fract(y/6.)-.5);
	float lock = smoothstep(.44,.45,s);
	float seam = smoothstep(.493,.496,s);
	float join = smoothstep(.368,.37,s);
	float power = smoothstep(.224,.238,z)*(1.-smoothstep(.458,.471,z))*COLOR.r;
	float ice = smoothstep(.485,.493,z)*(1.-smoothstep(.512,.52,z));
	float leds = .61+.39*step(.18,fract(y*2.7));
	float running = pow(.5+.5*cos(y*.36-time*3.1),16.);
	vec3 trim = mix(vec3(.048,.067,.088),vec3(.39,.44,.53),lock);
	vec3 base = style==4?mix(resin.rgb*.54,vec3(.038,.049,.067),lock):trim;
	base = mix(base,vec3(.01,.02,.031),smoothstep(.16,.19,z)*(1.-smoothstep(.51,.54,z)));
	base = mix(base,vec3(.36,.39,.45),smoothstep(.65,.67,z));
	base *= 1.-.86*seam;
	power *= 1.-.92*lock;
	// Keep alternating blocks on the embossed plastic below the luminous band.
	float tire = float(style==5 || style==6 || style==1);
	float mask = tire*smoothstep(-.17,.0,z)*(1.-smoothstep(.59,.62,z));
	float pattern = step(.49,fract((y+.47*z)*.15));
	vec3 hazard = style==1 ? vec3(.12,.34,.92) : (style==6 ? vec3(.067,.174,.031) : vec3(.93,.22,.006));
	if(sector==8 || sector==11) hazard=vec3(.85,.063,.021);
	base = mix(base,mix(vec3(.021,.03,.046),hazard,pattern),mask);
	float tube = smoothstep(.024,.043,z-.33)*(1.-smoothstep(.098,.115,z-.33));
	power *= mix(1.,.045+.25*tube,mask);
	if(style==2) {
		base=mix(base,vec3(.014,.036,.39),.74);
		power = smoothstep(.034,.12,z)*(1.-smoothstep(.59,.66,z))*COLOR.r*(1.-seam*.36);
		ice=0.;
	}
	base = mix(base,lamp.rgb,power);
	float low = smoothstep(-1.04,-.99,z)*(1.-smoothstep(-.86,-.81,z))*(1.-join);
	float marker = (1.-smoothstep(.28,.29,s))*smoothstep(.69,.7,z)*COLOR.r;
	ALBEDO = base*(.736+.438*gr.b);
	ROUGHNESS = .18+.21*gr.a;
	METALLIC = style==4?.38:.77;
	CLEARCOAT = .65;
	EMISSION = lamp.rgb*(power*(1.79+.41*leds+1.07*running)+low*.51)+vec3(.68,.85,.98)*(.75*ice+marker)*COLOR.r;
	if(style==2) EMISSION = lamp.rgb*(power*(1.81+.47*running)+.42*low);
	if(style==6){
		float shell=smoothstep(-.43,-.03,z)*(1.-smoothstep(.72,.76,z));
		float half_w=abs(fract((y+.86*z)/5.96)-.5);
		float paint=smoothstep(.238,.256,half_w);
		float fin=abs(fract((z-.125)*9.)-.5);
		float groove=(1.-smoothstep(.05,.178,fin))*smoothstep(.29,.397,z);
		float bright=(1.-smoothstep(.22,.385,fin))*smoothstep(.29,.397,z);
		vec3 resin_strip=mix(vec3(.037,.129,.054),vec3(.976,.453,.019),paint);
		resin_strip=mix(resin_strip,vec3(.886,.828,.598),bright*.52);
		resin_strip*=1.-.421*groove-.31*seam;
		ALBEDO=mix(ALBEDO,resin_strip*(.872+.33*gr.b),shell);
		EMISSION=mix(EMISSION,resin_strip*(.023+.119*bright),shell);
		METALLIC=mix(METALLIC,.164,shell);
		ROUGHNESS+=.17*groove;
	}
	if(style==1){
		float wedge = abs(fract(y/5.44+.5)-.5);
		float paint = wedge-.5*z*.264;
		float stencil = 1.-smoothstep(.249,.266,paint);
		float foil = 1.-smoothstep(.004,.016,abs(paint-.248));
		float suit = smoothstep(-.49,-.02,z)*(1.-smoothstep(.59,.657,z));
		vec3 cover = mix(vec3(.021,.034,.059),vec3(.034,.252,.821),stencil);
		vec3 ink = mix(cover,vec3(.94,.807,.036),foil);
		ALBEDO=mix(ALBEDO,ink*(.783+.39*gr.b),suit);
		METALLIC=mix(METALLIC,.34,suit);
		EMISSION+=suit*(cover*.211+foil*vec3(.34,.224,.002));
		float corridor=sector==1 ? smoothstep(1683.,1694.,y)*(1.-smoothstep(1986.,1999.,y))
			: smoothstep(1776.,1795.,y)*(1.-smoothstep(2209.,2223.,y))*COLOR.b;
		float light_panel=smoothstep(-.06,.07,z)*(1.-smoothstep(.61,.691,z));
		float shutter=1.-smoothstep(.397,.464,s);
		vec3 teal=mix(vec3(.012,.061,.118),vec3(.032,.777,1.13),smoothstep(.025,.51,z));
		EMISSION=mix(EMISSION,teal*(.51+.65*shutter),light_panel*corridor*COLOR.r);
		ALBEDO=mix(ALBEDO,teal*.38,light_panel*corridor*COLOR.r);
	}
	if(sector==0){
		float transfer=smoothstep(677.,691.,y)*(1.-smoothstep(968.,987.,y))+smoothstep(2160.,2172.,y)*(1.-smoothstep(2267.,2290.,y));
		float lab=1.-smoothstep(84.,98.,y)+smoothstep(3009.,3026.,y);
		vec3 hue=mix(vec3(.025,.056,.991),vec3(.99,.026,.467),transfer);
		hue=mix(hue,vec3(.648,.791,1.),lab);
		ALBEDO=mix(vec3(.016,.023,.049)*(.74+gr.b*.42),hue,power*.71)+.11*trim*seam;
		float lamp_pin=1.-smoothstep(.018,.056,abs(fract(y/5.5)-.5));
		float points=lamp_pin*smoothstep(.706,.745,z);
		EMISSION=hue*(power*(2.52+.36*leds+1.57*running)+low*.279+points*3.)+vec3(.68,.81,1.)*(1.72*ice+.76*exp(-abs(z-.31)*76.))*COLOR.r;
	}
	if(sector==5 || sector==10){
		float diagonal=step(.49,fract((y+.73*z)*.209));
		float rail_plate=smoothstep(-.075,.061,z)*(1.-smoothstep(.59,.71,z));
		vec3 kerb=mix(vec3(.015,.021,.036),vec3(.96,.186,.004),diagonal);
		ALBEDO=mix(ALBEDO,kerb*(.76+.32*gr.b),rail_plate);
		EMISSION=EMISSION*(1.-rail_plate)+kerb*rail_plate*.135;
	}
	if(sector==6 || sector==14){
		float diagonal=step(.49,fract((y+.73*z)*.206));
		float rail_plate=smoothstep(-.075,.061,z)*(1.-smoothstep(.59,.71,z));
		vec3 kerb=mix(vec3(.021,.107,.051),vec3(.923,.527,.018),diagonal);
		ALBEDO=mix(ALBEDO,kerb*(.73+.39*gr.b),rail_plate);
		EMISSION=EMISSION*(1.-rail_plate)+kerb*rail_plate*.079;
		METALLIC=mix(METALLIC,.34,rail_plate);
	}
	if(sector==7 || sector==12){
		vec3 hue=sector==7?vec3(.011,.026,.162):vec3(.016,.338,.316);
		if(sector==7 && y>134. && y<518.){
			float enamel=step(.49,fract((y+.47*z)*.197));
			hue=mix(vec3(.073,.086,.102),vec3(.474,.478,.421),enamel);
		}
		if(sector==12){
			float height=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).y;
			// The bypass below the elevator shares this station range.
			bool pier=y>2601. && y<2712. && height>27.;
			if(pier || (y>106. && y<513.)) hue=vec3(.753,.112,.017);
		}
		float ledge=smoothstep(.48,.57,z);
		float dash=1.-smoothstep(.078,.087,abs(abs((fract((y+.39*z)*.137)-.5)/.137)-.226));
		ALBEDO=mix(hue*(.713+.42*gr.b),hue*1.69,ledge);
		ALBEDO=mix(ALBEDO,vec3(.67,.765,.832),dash*smoothstep(-.83,-.5,z));
		METALLIC=.37;
		EMISSION=hue*(.123+.38*ledge+.37*running)*COLOR.r;
		EMISSION+=vec3(.23,.74,1.)*dash*.27+lamp.rgb*low*.52;
	}
	if(sector==8 || sector==11){
		bool vault = sector==8 && (y<38. || y>4696.);
		bool span = sector==11 && (y<66. || y>5052.);
		// The screened gallery and its landing share lap metres. The
		// lower jump still leads to the ivory guard beneath the bridge.
		bool gallery=y>3085. && y<3175.8 && (INV_VIEW_MATRIX*vec4(VERTEX,1.)).y>21.;
		bool upper = sector==11 && ((y>1433. && y<2329.) || gallery);
		float red = step(.49,fract((y+.36*z)/6.7));
		vec3 stone = vec3(.611,.443,.28);
		vec3 coaming = mix(vec3(.021,.026,.057),vec3(.86,.053,.019),red);
		vec3 enamel = sector==8 || upper ? coaming : stone;
		float highlight=smoothstep(.35,.57,z);
		float groove = 1.-smoothstep(.017,.041,abs(z-.31));
		vec3 trim_color=vec3(.989,.11,.008);
		if(vault || span){
			enamel=vault?vec3(.054,.064,.094):vec3(.34,.02,.005);
			trim_color=vault?vec3(1.,.192,.04):vec3(.122,1.,.01);
			if(span)highlight=smoothstep(.06,.11,z)*(1.-smoothstep(.58,.61,z))*step(.06,fract(y*.197));
		}
		float band = (sector==8 || upper) && !span && !vault ? .08 : 1.;
		ALBEDO=mix(enamel*(.764+.47*gr.b),trim_color,highlight*band)*(.99-.64*groove-.51*seam);
		METALLIC=.273;
		EMISSION=trim_color*(band*highlight*(.51+.16*running)+.061*groove)*COLOR.r+enamel*.067;
	}
	if(sector==9 || sector==13){
		float diagonal=step(.49,fract((y+.56*z)*.145));
		float rail_plate=smoothstep(-.075,.13,z)*(1.-smoothstep(.54,.65,z));
		vec3 safe = vec3(.89,.128,.004);
		if(sector==9 && (y<132. || y>4455. || (y>343. && y<547.))) safe = vec3(.175,.224,.299);
		vec3 enamel = mix(vec3(.794,.863,.921),safe,diagonal);
		ALBEDO = mix(ALBEDO,enamel*(.731+.44*gr.b),rail_plate);
		EMISSION = EMISSION*(1.-rail_plate)+enamel*rail_plate*.086;
		METALLIC = mix(METALLIC,.24,rail_plate);
	}
	if(sector==5 && COLOR.b>.5 && COLOR.g<.5){
		ALBEDO=mix(vec3(.051,.063,.071),vec3(.923,.182,.003),smoothstep(-.381,-.135,z))*(.814+.38*gr.b);
		METALLIC=.273;
		EMISSION=ALBEDO*.107;
		CLEARCOAT=.78;
	}
	if(COLOR.g>.5){
		// Ribbed end plate with three approach markers. The white
		// apertures wrap over the bevel so they read from above.
		float reach=abs(UV2.y);
		float x=abs(fract(UV2.y*1.418+.5)-.5);
		float rail=1.-smoothstep(.87,.994,reach);
		float corner=step(.992,reach)*smoothstep(.05,.46,z);
		float top=1.-smoothstep(.37,.51,abs(UV2.x+.02));
		float vent=smoothstep(-1.07,-.92,z)*(1.-smoothstep(-.32,-.29,z));
		float pin=1.-smoothstep(.087,.113,abs(fract(y*3.93)-.5));
		float lid=smoothstep(-.12,-.051,z);
		float face=1.-smoothstep(.063,.107,x+.069*abs(UV2.x+.21));
		float bevel=1.-smoothstep(.015,.051,abs(z+.18));
		float stripe=step(.46,fract(y*.75+z*.87));
		float portal=face*rail*smoothstep(-.68,-.18,z)*COLOR.b*smoothstep(-1.09,-.77,UV2.x);
		vec3 plate=mix(vec3(.017,.023,.052),vec3(.129,.177,.214),pin*vent);
		plate=mix(plate,vec3(.39,.46,.54),bevel+lid*top*.21);
		plate=mix(plate,vec3(.37,.214,.027),stripe*lid*(1.-top)*(1.-COLOR.b)*.81);
		ALBEDO=plate*(.77+.53*gr.b);
		EMISSION=vec3(.76,.922,1.)*portal*5.7+lamp.rgb*(corner*1.91+bevel*.95);
	}
	// Satin metal shoes under the glossy painted shell. A shallow catch
	// and two recessed bolt heads hold each pair of cast rail segments.
	// The underside spans the whole deck. It has no painted rail mask
	// and a constant first UV component, so map the plating in world
	// space. The transverse ribs still follow the longitudinal station.
	vec2 uv=vec2(y,z*1.79)*trim_tile.x;
	float ridge_slope=0.;
	if(underdeck!=0){
		vec3 point=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
		vec3 axis=abs(mat3(INV_VIEW_MATRIX)*NORMAL);
		vec2 chart=axis.y>.71?point.xz:(axis.x>axis.z?point.zy:point.xy);
		uv=chart*trim_tile.x;
		float bay=fract(y/6.+.5)-.5;
		float distance_m=6.*abs(bay);
		float sharp=1.-smoothstep(.064,.41,fwidth(y));
		float rib=1.-smoothstep(.216,.289,distance_m);
		float groove=1.-smoothstep(.024,.058,abs(distance_m-.181));
		float joint=1.-smoothstep(.016,.043,distance_m);
		float cut=1.-smoothstep(.013,.029,abs(distance_m-.073));
		float shade=.78+.22*smoothstep(.22,.38,distance_m);
		bool sand=sector==8 || sector==11;
		vec3 backing=sand?vec3(.243,.133,.066):vec3(.084,.125,.178);
		vec3 support=sand?vec3(.41,.202,.047):vec3(.204,.263,.335);
		ALBEDO=mix(backing,support,sharp*rib);
		ALBEDO*=shade*(1.-sharp*(.84*joint+.63*groove));
		EMISSION=(sand?vec3(.871,.29,.047):lamp.rgb)*cut*.42*sharp;
		CLEARCOAT=.16;
		METALLIC=.46;
		ROUGHNESS=.47;
		AO=shade*(1.-sharp*.41*groove);
		ridge_slope=sharp*sign(bay)*(.14*groove-.23*joint);
	}
	float close_up=1.-smoothstep(18.,76.,length(VERTEX));
	vec3 plated=texture(trim_albedo,uv).rgb;
	vec3 relief=texture(trim_arm,uv).rgb;
	vec2 xy=texture(trim_normal,uv).rg-.5;
	float cast_luma=dot(plated,vec3(.2126,.7152,.0722))*trim_tile.y;
	float latch=(1.-smoothstep(.129,.163,(.5-s)*6.))*smoothstep(-.36,-.19,z)*(1.-smoothstep(.48,.62,z));
	float fastener=length(vec2((.5-s)*6.-.057,abs(z-.158)-.198));
	float bevel=1.-smoothstep(.033,.048,fastener);
	float hollow=1.-smoothstep(.021,.028,fastener);
	float unlit=1.-smoothstep(.08,.26,max(EMISSION.r,max(EMISSION.g,EMISSION.b)));
	float bed=close_up*unlit;
	ALBEDO*=1.+bed*(clamp(cast_luma-1.,-.41,.42)*trim_tile.w-.27*latch+.24*(relief.r-1.));
	ALBEDO=mix(ALBEDO,vec3(.49,.57,.67)*(1.-.91*hollow),bed*bevel);
	ROUGHNESS=clamp(ROUGHNESS+bed*.26*(relief.g-.57),.17,.71);
	METALLIC=mix(METALLIC,.67,bed*latch);
	CLEARCOAT_ROUGHNESS=.23;
	NORMAL_MAP = vec3(.5+(gr.rg-.5)*.34+xy.yx*trim_tile.z*bed+vec2(0.,ridge_slope),1.);
}
