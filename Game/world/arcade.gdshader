shader_type spatial;
render_mode cull_disabled,depth_draw_opaque;

#include "scans.gdshaderinc"

// Each section uses a single skin with the finish ID in UV2. Trim,
// engraved stones, struts and panels all follow the local road frame.
uniform vec3 tint : source_color;
uniform vec3 trim : source_color;
uniform vec3 mineral : source_color;
uniform vec3 lamp : source_color;
uniform bool rockwork;
uniform bool masonry;
uniform bool frozen;
uniform bool molten;
uniform bool foliage;
uniform bool subsea;
uniform bool crossfade;
uniform float wind;
uniform vec4 pivots[16];
uniform vec4 drive_axes[16];
uniform sampler2D fields : repeat_enable,filter_linear_mipmap;
uniform sampler2D blade : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D blade_normal : hint_normal,filter_linear_mipmap_anisotropic;
uniform sampler3D joints : repeat_enable,filter_linear;
uniform sampler2D embers : source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D rock_albedo : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D rock_normal : hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D rock_arm : repeat_enable,filter_linear_mipmap;
uniform sampler2D skin_albedo : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D skin_normal : hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D skin_arm : repeat_enable,filter_linear_mipmap;
uniform vec4 rock_tile;
uniform vec4 skin_tile;

varying flat int finish_id;
varying vec3 site;
varying vec3 face;

vec3 spin(vec3 p,vec3 axis,float c,float s){
	return p*c+cross(axis,p)*s+axis*(dot(axis,p)*(1.-c));
}

void vertex(){
	int packed_finish=int(UV2.x+.5);
	finish_id=packed_finish & 31;
	int group=packed_finish >> 5;
	if(group>0){
		vec4 centre=pivots[group-1];
		vec4 shaft=drive_axes[group-1];
		float t=shaft.w*wind;
		float s=sin(t);
		if(centre.w>.5){
			// The trolley follows the slope of the cable without
			// tipping the cabin. It comes to rest before each hanger.
			VERTEX+=centre.xyz*s;
		}else{
			float c=cos(t);
			VERTEX=centre.xyz+spin(VERTEX-centre.xyz,shaft.xyz,c,s);
			NORMAL=spin(NORMAL,shaft.xyz,c,s);
		}
	}
	site=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	face=mat3(MODEL_MATRIX)*NORMAL;
}

float profile(float x,float edge,float aa){
	return 1.-smoothstep(edge-aa,edge+aa,x);
}

vec3 normal_frame(vec3 n,vec3 p,vec2 uv,vec2 slope){
	vec3 a=cross(dFdy(p),n);
	vec3 b=cross(n,dFdx(p));
	vec3 u=a*dFdx(uv.x)+b*dFdy(uv.x);
	vec3 v=a*dFdx(uv.y)+b*dFdy(uv.y);
	float rate=inversesqrt(max(1.e-10,max(dot(u,u),dot(v,v))));
	return normalize(n+(u*slope.x-v*slope.y)*rate);
}

void fragment(){
	int tag=finish_id;
	vec3 n=dot(NORMAL,VIEW)<0.?-NORMAL:NORMAL;
	vec3 plane=normalize(face);
	if(dot((VIEW_MATRIX*vec4(plane,0.)).xyz,n)<0.)plane=-plane;
	float sheen=0.;
	float rough=.65;
	float occlusion=1.;
	vec3 colour=vec3(.11);
	vec3 glow=vec3(0.);
	vec3 coords=site*.0058;
	vec3 noise=texture(fields,coords.xz+coords.yy*vec2(.34,-.81)).rgb;
	float cloud=noise.r*.68+noise.g*.32;
	float fringe=1.-clamp(dot(n,VIEW),0.,1.);
	float tone=clamp(UV2.y,.2,1.42);
	if(tag==4){
		colour=lamp;
		glow=lamp*3.1+vec3(.28);
		rough=.18;
	}else if(tag==15){
		// Moving arc lights. The phase is measured in turns on the lathe.
		float chase=cos(UV.x*18.849556-wind*2.85+.22*site.y);
		float packet=smoothstep(.22,.96,chase);
		colour=lamp*.72;
		glow=lamp*(.83+2.18*packet)+vec3(.21)*packet;
		rough=.14;
	}else if(tag==19){
		// Wind-packed snow on alpine roofs. Keep the snow in the main mesh.
		vec2 chart=site.xz*.19;
		vec3 flakes=texture(fields,chart).rgb;
		colour=mix(vec3(.39,.55,.72),vec3(.87,.968,1.),clamp(.17+cloud*.95+flakes.g*.13,0.,1.));
		n=normal_frame(n,VERTEX,chart,(flakes.rb-vec2(.5))*.17);
		rough=.65+.23*flakes.g;
	}else if(tag==16){
		// Glossy red lacquer of the mountain cableway.
		colour=vec3(.82,.036,.009)*(.76+.31*noise.r);
		glow=vec3(.081,.002,.001);
		sheen=.28;
		rough=.197;
	}else if(tag==17 || tag==18){
		// An orrery's little sun, a crucible or the cold core of an inductor.
		vec2 chart=site.xz*.086+site.y*.11;
		vec3 plasma=texture(fields,chart+wind*vec2(.031,.045)+noise.r*.27).rgb;
		float hot=smoothstep(.25,.78,dot(plasma,vec3(.54,.17,.29))+.15*fringe);
		colour=tag==17?vec3(1.,.32,.021):lamp;
		glow=tag==17?mix(vec3(.81,.057,.003),vec3(2.94,1.26,.051),hot):
			mix(lamp*.43,vec3(.26)+lamp*1.72,hot);
		rough=.18;
		sheen=.12;
	}else if(tag==14){
		vec3 frond=texture(blade,UV).rgb;
		vec2 ribs=texture(blade_normal,UV).rg*2.-1.;
		n=normal_frame(n,VERTEX,UV,ribs*.78);
		colour=frond*vec3(1.16,1.64,.83)*(.95+.39*cloud);
		glow=vec3(.014,.032,.002)+colour*vec3(.056,.2,.043);
		rough=.46;
	}else if(tag==7){
		// Depth bands, trapped bubbles and a fine layer of frost around
		// the rim, all over the same continuous world-space mineral grain.
		vec2 chart=vec2(site.x+.49*site.z,site.y*.66-site.z*.89)*.091;
		vec3 layers=texture(fields,chart*.61).rgb-.5;
		vec3 stria=texture(fields,chart*vec2(.58,2.73)+.147*layers.rg).rgb;
		vec2 micro=chart*1.35+.162*layers.br;
		vec2 slope=texture(skin_normal,micro).rg*2.-1.;
		float salt=texture(skin_albedo,micro).g*skin_tile.y;
		float inclusion=texture(rock_albedo,chart*.74).g*rock_tile.y;
		float line=abs(layers.r+.28*(stria.r-.5)+.063*(salt-.85));
		float crystal=1.-smoothstep(.006,.026+fwidth(line)*.62,line);
		float veil=smoothstep(.72,1.52,salt*.52+inclusion*.26+.53*stria.r);
		float ice_light=.064+.29*veil+.22*stria.g+.35*fringe+.21*crystal;
		colour=mix(mineral*vec3(.29,.50,.77),vec3(.81,.98,1.),ice_light);
		glow=mix(lamp,vec3(.124,.56,.67),.62)*(.065+.24*pow(fringe,2.4)+.046*stria.b+.09*crystal);
		n=normal_frame(n,VERTEX,micro,slope*(.13+.19*veil));
		rough=.104+.158*veil+.075*stria.g;
		sheen=.087;
	}else if(rockwork && (tag==0 || tag==13 || tag==8)){
		vec3 pigment,arm,relief;
		vec3 w=plane*plane;
		w*=w;
		w/=max(.001,w.x+w.y+w.z);
		vec3 chart=site*vec3(1.,-1.,1.);
		float scale=rock_tile.y;
		float strength=rock_tile.z;
		if(tag==13){
			if(foliage){
				// Winding aerial roots use the fibre direction of the sweep.
				vec2 slope;
				vec2 bark=UV*skin_tile.x*vec2(.37,.84);
				scan_plane(skin_albedo,skin_arm,skin_normal,bark,dFdx(bark),dFdy(bark),true,pigment,arm,slope);
				n=normal_frame(n,VERTEX,bark,slope*.91);
				relief=vec3(0.);
			}else{
				scan_stone(skin_albedo,skin_arm,skin_normal,chart*skin_tile.x*.92,w,pigment,arm,relief);
			}
			scale=skin_tile.y;
			strength=skin_tile.z;
		}else{
			scan_stone(rock_albedo,rock_arm,rock_normal,chart*rock_tile.x*1.35,w,pigment,arm,relief);
		}
		vec3 base=mineral;
		vec3 signal=clamp(pigment*scale,.14,2.2);
		float grain=dot(signal,vec3(.27,.58,.15));
		float seam=texture(fields,(site.xz*.19+vec2(site.y*.07,-site.y*.31))*.67).g;
		if(crossfade){
			vec2 local=site.xz*vec2(.172,.127)+site.y*vec2(.08,-.18);
			float grit=texture(fields,local*1.87).r-.5;
			signal*=1.+grit*.44;
			relief+=grit*.13*vec3(1.,.2,-1.);
		}
		if(frozen){
			base=mix(mineral*vec3(.53,.71,.99),vec3(.74,.87,1.),tag==13?.86:smoothstep(.57,.87,cloud+.21*plane.y));
			glow=mineral*(.05+.14*fringe*fringe+.08*noise.b);
		}else if(foliage){
			base=tag==13?vec3(.302,.154,.064):mix(vec3(.172,.144,.086),mineral*1.17,smoothstep(.47,.67,cloud+seam*.16+plane.y*.22));
			if(tag==13)base=mix(base,vec3(.15,.256,.031),smoothstep(.67,.85,cloud+plane.y*.16));
		}else if(molten){
			base*=.67;
			if(tag==8){
				// Cold basalt separates the fissures. The geometry and
				// centres of the cracks stay fixed when the magma pulses.
				vec2 hot_uv=vec2(site.x+.54*site.z,site.y+.87*site.z)*.061;
				vec3 shear=texture(fields,hot_uv*.355).rgb-.5;
				vec3 cell=site*vec3(.054,.045,.054)+shear*.058+vec3(seam*.013);
				float major=textureLod(joints,cell,0.).r;
				float minor=textureLod(joints,cell.zxy*2.17+vec3(.33,.86,.54),0.).r;
				float thickness=clamp(.074+.047*shear.g+.25*length(fwidth(cell)),.049,.32);
				float crevice=(1.-smoothstep(.014,thickness,major))*.083/thickness;
				float trail=(1.-smoothstep(.008,.66*thickness,minor))*(1.-smoothstep(.065,.265,major));
				float heat=sqrt(texture(embers,hot_uv*.62+shear.bg*.08-vec2(wind*.019,wind*.005)).r);
				float pulse=.86+.14*sin(wind*1.89+site.y*.43+.61*site.x);
				float active_flow=smoothstep(.12,.76,.58*noise.g+.43*heat+.41*shear.x);
				float active_level=(crevice+.46*trail)*(.47+active_flow)*pulse;
				base*=.54+.43*grain;
				glow=vec3(.066,.008,.001)*active_flow+vec3(2.26,.205,.007)*active_level;
				glow+=vec3(1.,.74,.07)*smoothstep(.45,1.17,active_level);
			}
		}else if(!subsea){
			float band=sin(site.y*1.61+noise.b*7.9+seam*.68)+.58*sin(site.y*3.92+cloud*5.);
			base*=vec3(1.02,.92,.89)+band*vec3(.09,.109,.114);
		}
		colour=base*mix(vec3(1.),signal,.71)*(.71+.46*cloud);
		rough=frozen && tag!=13?.21+.28*arm.g:clamp(.24+.63*arm.g,.46,.95);
		occlusion=mix(.5,1.,arm.r);
		vec3 grad=relief-dot(plane,relief)*plane;
		n=normalize(n+mat3(VIEW_MATRIX)*grad*strength*.76);
	}else{
		vec2 chart=UV*skin_tile.x;
		vec3 pigment=texture(skin_albedo,chart).rgb;
		vec3 arm=texture(skin_arm,chart).rgb;
		vec2 slope=texture(skin_normal,chart).rg*2.-1.;
		vec3 sample_value=clamp(pigment*skin_tile.y,.1,2.1);
		float grain=clamp(dot(sample_value,vec3(.3,.55,.15)),.32,1.9);
		float damp=.47+.52*arm.r;
		float detail=.57;
		vec2 cells=UV/vec2(4.21,2.84);
		vec2 dist=.5-abs(fract(cells)-.5);
		vec2 aa=max(vec2(.001),fwidth(cells)*.67);
		float crack=max(profile(dist.x,.006,aa.x),profile(dist.y,.008,aa.y));
		crack*=1.-smoothstep(.013,.083,max(aa.x,aa.y));
		rough=clamp(.19+.55*arm.g,.23,.69);
		sheen=.43;
		colour=tint;
		if(tag==2){
			colour=vec3(.051,.069,.086);
			sheen=.57;
		}else if(tag==3){
			colour=trim;
			sheen=.18;
			rough=.18+.22*arm.g;
			detail=.22;
		}else if(tag==5){
			float fin=UV.y*2.7;
			float band=fract(fin);
			float grad=fwidth(fin);
			colour=mix(vec3(.021,.028,.034),tint*.51,smoothstep(.57,.84,band)*(1.-smoothstep(.13,.41,grad)));
			detail=.18;
		}else if(tag==20){
			// A stepped stone fret and inset jade along the cornice.
			vec2 local=UV*vec2(.24,.49);
			vec2 p=abs(fract(local)-.5);
			float step_x=floor(p.x*6.)/6.;
			float edge=min(.24,.018+max(fwidth(local.x),fwidth(local.y)));
			float band=profile(abs(p.y-step_x-.055),.062,edge);
			float seam=profile(abs(p.x-.425),.035,edge);
			colour=mix(vec3(.016,.14,.116),vec3(.044,.54,.32),.39+cloud*.53);
			colour=mix(colour,vec3(.71,.81,.39),max(band,seam)*.88);
			glow=vec3(.013,.109,.066)*band;
			rough=.18+.24*arm.g;
			sheen=.16;
			detail=.56;
		}else if(tag==6){
			// Stepped medallions with an inlaid eye along the lintels.
			vec2 local=UV*vec2(.34,.48);
			vec2 p=abs(fract(local)-.5);
			float eye=p.x+p.y*.85;
			float edge=fwidth(local.x)+fwidth(local.y)+.001;
			float band=profile(abs(eye-.307),.047,edge)+.68*profile(abs(p.y-.406),.036,edge);
			float inlay=profile(eye,.13,edge);
			colour=mix(mineral*.28,trim,min(1.,band+inlay));
			sheen=.44;
			glow=lamp*inlay*.45;
			detail=.23;
		}else if(tag==9){
			colour=masonry?vec3(.88,.52,.138):mix(vec3(.64,.74,.78),trim,.22);
			sheen=.78;
			rough=.18+.15*arm.g;
			detail=.22;
		}else if(tag==12){
			float bay=1.-max(profile(dist.x,.021,aa.x),profile(dist.y,.031,aa.y));
			colour=mix(vec3(.043,.061,.084),vec3(.042,.133,.18)+tint*.11,bay);
			glow=lamp*bay*(.1+.36*dist.y+.22*fringe+.12*cloud);
			detail=.05;
			rough=.16;
		}else if(masonry){
			colour=mix(tint,mineral,.4+.29*cloud)*mix(vec3(1.),sample_value,.69);
			sheen=.015;
			detail=1.;
			rough=.46+.4*arm.g;
		}else{
			float screw=length((dist-vec2(.034,.051))*vec2(1.48,1.));
			float rivet=profile(screw,.022,aa.x+aa.y);
			colour=mix(tint,vec3(.19,.21,.23),rivet);
			colour*=1.-crack*.65;
			if(tag==11)colour*=.67;
		}
		n=normal_frame(n,VERTEX,chart,slope*detail*skin_tile.z);
		colour*=mix(1.,grain,detail*.54)*(.87+.22*cloud);
		occlusion=damp;
	}
	if(subsea){
		vec2 water=site.xz*.052+site.y*.026;
		float caustic=texture(fields,water+vec2(wind*.022,wind*.038)).b;
		glow+=vec3(.2,.8,1.)*colour*smoothstep(.55,.78,caustic)*.32;
	}
	ALBEDO=clamp(colour*tone,vec3(.004),vec3(.95));
	AO=occlusion;
	NORMAL=n;
	METALLIC=sheen;
	ROUGHNESS=rough;
	EMISSION=glow*tone+colour*.028;
}
