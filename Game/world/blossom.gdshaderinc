// Greenhouse varieties use both sides of a curved, continuous sheet.
// 0 orchid, 1 trumpet, 2 comet lily and 3 solar lily, 4 desert agave.
#include "tissue.gdshaderinc"
uniform int variety=0;
uniform vec3 petal_dye : source_color=vec3(0.);
uniform vec3 nectar : source_color=vec3(0.);
uniform vec4 glade=vec4(0.);
varying flat float bloom;
uniform float wind=0.;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
uniform sampler2D leaf : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D leaf_normal : hint_normal, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D petal : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D petal_normal : hint_normal, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D pollen : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain_normal : hint_normal, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D stipe : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stipe_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying float ribbing;
varying flat int slot;
varying flat float phase;
varying vec3 world_p;
varying vec3 world_n;
varying float height;

#include "form_mix.gdshaderinc"

void vertex(){
	form_mask=form_coverage(VERTEX_ID,MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	slot=int(floor(UV.x));
	phase=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(.73,.58)))*193.);
	bloom=0.;
	if(glade.w>0.) {
		float r=distance(MODEL_MATRIX[3].xyz,glade.xyz)/glade.w;
		bloom=(1.-smoothstep(.41,1.08,r))*(.67+.27*phase+.063*sin(wind*1.52+phase*24.));
	}
	height=VERTEX.y;
	ribbing=.5+.5*cos(UV2.x*TAU*7.);
	mat3 axes=mat3(MODEL_MATRIX);
	vec3 span=vec3(dot(axes[0],axes[0]),dot(axes[1],axes[1]),dot(axes[2],axes[2]));
	world_n=normalize(axes*(NORMAL/max(vec3(.000001),span)));
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	// Flower, filaments and pollen travel together. The roots stay put.
	if(variety<2){
		float wave=phase*6.28+wind*1.6;
		float amp=smoothstep(.03,5.,VERTEX.y);
		if(variety==1)amp*=.331+1.47*smoothstep(13.,31.,VERTEX.y);
		VERTEX.x+=amp*.177*sin(wave+VERTEX.y*.4+VERTEX.z*.13);
		VERTEX.z+=amp*.133*cos(wave+VERTEX.x*.51);
	}else{
		float wave=wind*1.63+phase*9.521;
		float sway=sin(wave+.283*VERTEX.y)+.41*sin(2.71*wave+VERTEX.z*.61);
		VERTEX.xz+=smoothstep(.04,4.1,VERTEX.y)*.171*vec2(sway,.57*cos(wave*.793));
	}
}

#ifdef NEAR_BOOM
#include "sightline.gdshaderinc"
#endif

void fragment(){
	if(skip_form(FRAGCOORD.xy,form_mask))discard;
#ifdef NEAR_BOOM
	if(blocks_car(VERTEX,CAMERA_POSITION_WORLD,FRAGCOORD.xy,false)) discard;
#endif
	bool lily=variety>=2;
	bool solar=variety==3;
	int i=slot;
	float t=clamp(lily?UV2.y:-UV2.y,0.,1.);
	float s=clamp(lily?UV2.x*2.-1.:UV2.x,-1.,1.);
	float u=abs(s);
	float vis=lily?clamp(UV.y,0.,1.):.64+.36*smoothstep(.81,16.,height);
	vec3 n=normalize(world_n);
	vec3 base=vec3(.11,.23,.037);
	float light=.108;
	vec3 veins=vec3(.0);
	float wax=.162;
	float rough=.472;
	float translucent=.323;
	float facing=abs(dot(NORMAL,VIEW));
	bool raceme=variety==4;
	if(raceme && (i==33 || i==44)){
		// Follow each fluted cup up the outside and over its scalloped lip.
		// Fold one scanned Gazania blade into the six lobes. The cosine
		// and its derivative agree on either side of the wrap.
		float angle=6.*TAU*UV2.x;
		float petal_u=cos(angle);
		float crown=clamp(1.-abs(11.-14.*t)/11.,.0,1.);
		vec2 chart=blossom_chart(petal_u*.947,crown);
		vec3 tex=texture(petal,chart).rgb;
		vec2 folds=texture(petal_normal,chart).rg*vec2(2.,-2.)+vec2(-1.,1.);
		float vein=dot(tex,vec3(.236,.644,.12));
		float flute=.5-.5*petal_u;
		float seam=smoothstep(.57,1.,petal_u);
		float rim=1.-smoothstep(.013,.138,abs(t-.776));
		bool amber=i==44;
		vec3 root=amber?vec3(.39,.027,.001):vec3(.644,.093,.003);
		vec3 tone=amber?vec3(.971,.221,.013):vec3(1.,.616,.029);
		vec3 lip=amber?vec3(1.,.611,.086):vec3(1.,.862,.291);
		base=mix(root,tone,smoothstep(.015,.571,t+.12*flute));
		base=mix(base,lip,.72*rim+.17*flute);
		base*=clamp(.897+1.76*(vein-.41)+.081*flute-.145*seam,.537,1.161);
		base*=1.-.428*smoothstep(.785,.98,t);
		n=normalize(n+growth_gradient(world_p,n,chart,folds)*.699);
		rough=.46;
		wax=.139;
		light=.152+.173*rim+.058*(1.-facing);
		translucent=.283;
	}else if(lily?(i==32 || i==44 || i==56 || i==33):i==12){
		vec2 chart=blossom_chart(s,t);
		vec3 tex=texture(petal,chart).rgb;
		vec2 folds=texture(petal_normal,chart).rg*vec2(2.,-2.)+vec2(-1.,1.);
		float fibre=dot(tex,vec3(.236,.644,.12));
		float edge=smoothstep(.839,1.,max(u,t));
		float seam=1.-smoothstep(.004,.045+.69*fwidth(s),u);
		// Darken the recessed center. Draw out the narrow markings from
		// the actual ribs of Gazania as the blade curls back to the light.
		float fade=smoothstep(.073,.37,t)*(1.-smoothstep(.38,.893,t));
		float spread=.064+.296*fade;
		float band=1.-smoothstep(.027,spread,u+.112*(tex.g-.31));
		vec3 fleck=texture(fields,vec2(s*.16,t*.492)+phase).rgb;
		float ridge=clamp(.47+1.93*(tex.g-.306)+.48*folds.y,.0,1.);
		float mark=smoothstep(.601,.707,fleck.g+.132*folds.x)*fade;
		vec3 throat=solar?vec3(.391,.027,.002):vec3(.087,.001,.025);
		vec3 violet=mix(vec3(.172,.004,.331),vec3(.537,.008,.163),phase);
		if(i==56)violet*=vec3(.68,.75,1.31);
		if(variety==1)violet=mix(violet,vec3(.353,.011,.259),.27);
		vec3 dye=solar?mix(vec3(.838,.088,.003),vec3(.941,.294,.009),float(i==33)):violet;
		if(dot(petal_dye,petal_dye)>.01){
			dye=mix(dye,petal_dye*(.58+.29*phase),.39+.29*phase);
			dye=mix(dye,vec3(.072,.032,.432),bloom);
		}
		vec3 lip=solar?vec3(1.,.616,.079):vec3(.92,.139,.444);
		vec3 flare=solar?vec3(1.,.622,.089):vec3(.847,.193,.381);
		base=mix(throat,dye,smoothstep(.024,.493,t));
		base=mix(base,lip,.449*edge+.213*smoothstep(.232,.608,tex.g)*ridge);
		base=mix(base,flare,(lily?.858:.61)*fade*(.764*band+.236*seam));
		base*=clamp(.882+2.49*(fibre-.392)+.307*(ridge-.41)+.073*seam,.483,1.181);
		base=mix(base,throat,.38*mark);
		if(bloom>.0) {
			// Let only the veins, dots and translucent scalloped edges
			// glow. Keep the recessed folds to read the flower's shape.
			float flecks=mark*(.31+.69*fibre);
			float lines=max(edge*.96,.58*band+.23*seam);
			vec3 ink=mix(vec3(.44,.082,.92),nectar,.37+.51*phase);
			veins=ink*(.062+lines*(.12+.55*ridge)+.83*flecks)*bloom;
		}
		n=normalize(n+growth_gradient(world_p,n,chart,folds)*.913);
		light=.136+.095*edge+.037*(1.-facing);
		wax=.138+.164*edge;
		rough=.543-.162*ridge;
		translucent=.386;
	}else if((variety==1 && i==30) || (raceme && (i==23 || i==45))){
		vec2 chart=vec2(UV2.x,raceme?UV2.y:-UV2.y);
		float span=length(chart-.5);
		vec3 grains=texture(pollen,chart).rgb;
		vec2 folds=texture(grain_normal,chart).rg*vec2(2.,-2.)+vec2(-1.,1.);
		float fine=texture(fields,chart*4.58+phase).g;
		float seed=smoothstep(-.116,.637,grains.g+.105*(fine-.5));
		float rim=1.-smoothstep(.034,.32,span);
		vec3 pollen_dye=mix(vec3(.53,.049,.004),vec3(.954,.31,.026),seed);
		if(raceme)pollen_dye=mix(vec3(.77,.312,.019),i==23?vec3(1.,.938,.614):vec3(1.,.728,.097),seed);
		base=pollen_dye*mix(vec3(.479,.367,.312),vec3(1.047,1.464,1.087),rim);
		base*=.612+.271*grains.r+.338*fine;
		veins=nectar*bloom*(.274+.82*seed)*(.39+.61*rim);
		n=normalize(n+growth_gradient(world_p,n,chart,folds)*.873);
		wax=.063;
		rough=.764;
		light=.101+.174*rim;
		translucent=.137;
	}else if(lily?(i==34 || i==57):(i==11 || (i==10 && variety==0))){
		vec2 chart=anthurium_chart(s,t);
		vec3 sprout=texture(leaf,chart).rgb;
		vec2 folds=texture(leaf_normal,chart).rg*vec2(2.,-2.)+vec2(-1.,1.);
		float line=1.-smoothstep(.003,.051-.026*t,u);
		base=sprout*mix(vec3(.79,1.07,1.09),vec3(1.42,1.68,.74),phase);
		base=mix(base,vec3(.293,.413,.063),.47*line);
		base*=.47+.687*smoothstep(.031,.88,t);
		base=mix(base,vec3(.018,.28,.21)*(.47+sprout.g),bloom*.68);
		veins=nectar*bloom*(.136*line+.091*smoothstep(.82,.98,u));
		n=normalize(n+growth_gradient(world_p,n,chart,folds)*.87);
		wax=.21;
		rough=.451;
		translucent=.439;
	}else if((!lily && (i==31 || i==10) && fract(UV.x)>.5) || (raceme && i==26)){
		// The axial coordinate measures arc length. The other wraps
		// continuously around the bowed green stalk and the seed pod.
		bool node=i==31 && variety==1;
		float wraps=node?4.:(variety==0?1.:2.);
		float a=UV2.x;
		float angle=(a*7.+t*.103)*TAU;
		float groove=.5+.5*cos(angle);
		vec2 chart=vec2(.027+.945*t,phase+wraps*a);
		vec3 bark=texture(stipe,chart).rgb;
		vec2 folds=texture(stipe_normal,chart).rg*vec2(2.,-2.)+vec2(-1.,1.);
		float grain=clamp(dot(bark,vec3(.25,.68,.07)),.034,.781);
		vec3 cool=vec3(.008,.066,.029);
		vec3 gold=vec3(.153,.337,.019);
		float facing_up=.136+.749*t+.136*phase;
		vec3 spring=mix(cool,gold,clamp(facing_up-.108+.14*groove,.0,1.));
		if(node){
			spring=mix(vec3(.015,.083,.012),vec3(.213,.342,.033),.281+.477*groove+.17*t);
			spring=mix(spring,vec3(.039,.133,.026),.84*smoothstep(.787,.974,t));
		}
		float vein=clamp(.596+.919*grain+.119*groove,.531,1.438);
		base=spring*vein+vec3(.099,.083,.026)*max(.0,grain-.29);
		vec2 slope=folds*vec2(.379,.577)+vec2(.0,(node?.102:.058)*sin(angle));
		n=normalize(n+growth_gradient(world_p,n,chart,slope));
		light=.093+.048*groove;
		rough=.426+.213*grain;
		wax=.129+.157*vein;
		translucent=.123;
	}else{
		vec3 grain=texture(fields,world_p.xz*.19+.093*world_p.y).rgb;
		float flutes=ribbing;
		base=mix(vec3(.012,.091,.007),vec3(.173,.341,.013),.5*grain.g+.33*flutes+.1*phase);
		if((lily && i==13) || (!lily && i==5)){
			vec3 seeds=texture(fields,world_p.xy*1.37+world_p.z*.278).rgb;
			base=mix(vec3(.943,.218,.019),vec3(1.,.622,.117),smoothstep(.048,.998,seeds.g));
			light=.253+.276*seeds.b;
			veins=nectar*bloom*(.69+.87*seeds.r);
			rough=.659;
			wax=.079;
		}else if((lily && i==59) || (!lily && i==8)){
			base=mix(vec3(.738,.286,.041),vec3(1.,.797,.276),grain.b);
			light=.249;
		}else if(lily && i==45){
			base=mix(vec3(.523,.036,.004),vec3(.966,.468,.011),.61*flutes+.39*grain.g);
			light=.219;
		}else if(lily && i==16){
			base=vec3(.142,.274,.021);
		}
	}
	base*=.38+.62*vis;
	NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz)*(FRONT_FACING?1.:-1.);
	ALBEDO=base;
	ROUGHNESS=rough;
	CLEARCOAT=wax;
	CLEARCOAT_ROUGHNESS=.29;
	AO=vis;
	EMISSION=base*light+veins;
	BACKLIGHT=base*translucent;
}
