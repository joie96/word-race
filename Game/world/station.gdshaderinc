#include "world_inputs.gdshaderinc"
#include "tissue.gdshaderinc"
uniform vec4 cast_tile = vec4(0.);
uniform sampler2D cast_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D cast_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D cast_arm : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform sampler2D ivy_color : source_color, filter_linear_mipmap;
uniform sampler2D ivy_normal : hint_normal, filter_linear_mipmap;
uniform sampler2D ivy_roughness : hint_default_white, filter_linear_mipmap;
varying flat int partner;

const vec3 swatch[39] = vec3[39](
	vec3(.112,.155,.191),vec3(.76,.815,.87),vec3(.017,.024,.036),vec3(.43,.53,.60),
	vec3(.38,.148,.037),vec3(.94,.56,.11),vec3(.006,.54,1.),vec3(1.,.006,.002),
	vec3(1.,.31,.016),vec3(.76,.91,1.),vec3(.147,.363,.018),vec3(.029,.17,.025),
	vec3(.92,.032,.35),vec3(.137,.042,.016),vec3(.17,.18,.214),vec3(.321,.148,.061),
	vec3(.086,.46,.89),vec3(.107,.102,.117),vec3(.022,.148,.26),vec3(.673,.40,.176),
	vec3(.48,.212,.068),vec3(.014,.028,.162),vec3(.68,.75,.81),vec3(.061,1.,.086),
	vec3(.91,.18,.013),vec3(.116,.044,.023),vec3(.021,.641,.97),vec3(.008,.37,.45),
	vec3(.409,.42,.421),vec3(.553,.223,1.),vec3(.81,.057,.086),vec3(.015,.102,.05),
	vec3(.021,.028,.036),vec3(.142,.044,.307),vec3(.49,.221,.067),vec3(.018,.764,1.),
	vec3(.71,.81,1.),vec3(1.,.196,.006),vec3(.817,.66,.307));

float hash(vec2 p){
	vec3 z=fract(p.xyx*vec3(.1031,.11369,.13787));
	z+=dot(z,z.yzx+17.17);
	return fract((z.x+z.y)*z.z);
}

#ifdef NEAR_BOOM
#include "form_mix.gdshaderinc"
#endif

void vertex(){
#ifdef NEAR_BOOM
	form_mask=form_coverage(VERTEX_ID,MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
#endif
	slot = int(clamp(floor(UV.x),0.,38.));
	// Sandstone footings use the local drop and bottom bevel height.
	// Carry the masonry coordinates into the slope in every pass.
	if((sector==8 || sector==11) && INSTANCE_CUSTOM.y<-.3 && VERTEX.y<INSTANCE_CUSTOM.y)
		VERTEX.y-=INSTANCE_CUSTOM.x;
	local_p = VERTEX;
	seed = fract(sin(dot(MODEL_MATRIX[3].xz,vec2(.73,.58)))*193.);
	partner=0;
	if(motion==59){
		float t=wind*.411+seed*6.28;
		mat2 spin=mat2(vec2(cos(t),sin(t)),vec2(-sin(t),cos(t)));
		VERTEX.xz=spin*VERTEX.xz;
		NORMAL.xz=spin*NORMAL.xz;
		VERTEX.y+=.106*sin(5.1*t);
	} else if(motion==60){
		float t=.079*sin(.328*wind+6.283*seed);
		mat2 swivel=mat2(vec2(cos(t),sin(t)),vec2(-sin(t),cos(t)));
		VERTEX.xz=swivel*VERTEX.xz;
		NORMAL.xz=swivel*NORMAL.xz;
	} else if(motion==58){
		float direction=sign(VERTEX.x);
		vec2 center=vec2(27.5*direction,69.21);
		float t=direction*wind*1.43;
		mat2 spin=mat2(vec2(cos(t),sin(t)),vec2(-sin(t),cos(t)));
		VERTEX.xy=center+spin*(VERTEX.xy-center);
		NORMAL.xy=spin*NORMAL.xy;
	}
	if(motion==33 && sector==3){
		partner=local_p.x<0.?1:2;
		if((slot==10 && UV2.x>0.) || (slot==11 && UV2.x<-.5)){
			// A smooth offset shared by stems and leaves. Zero at the lip.
			float flex=1.-smoothstep(12.81,17.09,local_p.y);
			float breeze=1.47*wind+.855*local_p.x+seed*6.283;
			VERTEX.xz+=flex*vec2(.077*sin(breeze),.064*sin(1.38*breeze+.61*local_p.y));
		}
	} else if(motion==33 && sector==1){
		partner=local_p.y<34. || (abs(local_p.x)<7. && local_p.y>70.)?1:2;
	}
	if(motion==33 && sector==2){
		// Adjacent video panels share a clock and alternate content. The
		// MultiMesh transform is available per instance in this stage.
		vec2 p=MODEL_MATRIX[3].xz;
		if(length(p-vec2(188.,-334.))<16.)partner=p.x>191.?2:1;
		if(length(p-vec2(-306.,438.))<13.)partner=p.y>438.?2:1;
	}
	if(motion==35){
		float t=wind*.177+seed*3.1;
		VERTEX.x+=sin(t)*6.21;
		VERTEX.z+=.61*sin(t*.71)*local_p.y;
		VERTEX.y+=2.11*sin(t*1.41)+.018*cos(t*1.27)*local_p.z;
	}else if(motion==1){
		float x=wind*.43+seed*3.2;
		VERTEX.z+=.83*sin(x);
		VERTEX.x+=.45*cos(x*.74);
		VERTEX.y+=.41*sin(x+local_p.z*.31);
	}
	if(motion==50 || motion==51){
		float a=wind*(motion==50?.294:-.213);
		mat2 drive=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
		VERTEX.xy=drive*VERTEX.xy;
		NORMAL.xy=drive*NORMAL.xy;
	}
	if(motion==24) VERTEX.y+=.46*sin(wind*1.6);
	if(motion==29){
		// 25 m pendulum. The clearance check includes the swept volume.
		float a=.064*sin(wind*.6264+seed*3.1);
		mat2 swing=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
		VERTEX.xy=swing*VERTEX.xy;
		NORMAL.xy=swing*NORMAL.xy;
	}
	if(motion==21){
		float h=smoothstep(80.7,94.,local_p.y);
		float phase=wind*4.74+seed*3.71+local_p.z*.67;
		VERTEX.x+=h*(1.71+sin(phase)+sin(wind*4.16));
		VERTEX.z+=h*(1.21*cos(phase*1.24));
		VERTEX.y+=h*(1.64*sin(phase*2.83)+1.08*cos(phase*2.2));
	}
	if(motion==8){
		vec2 root = (MODEL_MATRIX*vec4(UV2.x,0.,UV2.y,1.)).xz;
		float y=ground_at(root);
		VERTEX.y -= (slot==16?.24:.134)*(1.-smoothstep(.0,.37,VERTEX.y));
		VERTEX.y += (y-MODEL_MATRIX[3].y-.26)/max(.001,length(MODEL_MATRIX[1].xyz));
	}
	world_p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	// Non-uniform scale is common in the composited escarpments. Take the
	// reciprocal of each squared length before rotating the smooth normal.
	mat3 axes=mat3(MODEL_MATRIX);
	vec3 span=vec3(dot(axes[0],axes[0]),dot(axes[1],axes[1]),dot(axes[2],axes[2]));
	world_n=normalize(axes*(NORMAL/max(vec3(.000001),span)));
	if(terrain){
		ivec2 d=textureSize(relief,0)-ivec2(1);
		ivec2 c=clamp(ivec2(round((world_p.xz-relief_corner)/cell_size)),ivec2(0),d);
		float y=texelFetch(relief,c,0).x;
		float west=texelFetch(relief,max(ivec2(0),c-ivec2(1,0)),0).x;
		float east=texelFetch(relief,min(d,c+ivec2(1,0)),0).x;
		float north=texelFetch(relief,max(ivec2(0),c-ivec2(0,1)),0).x;
		float south=texelFetch(relief,min(d,c+ivec2(0,1)),0).x;
		world_n=normalize(vec3(west-east,cell_size*2.,north-south));
		VERTEX.y = y;
		world_p.y = y;
	}
}

float line(float d,float w){
	float a=max(.002,fwidth(d)*.69);
	return (1.-smoothstep(w-a,w+a,abs(d)))*min(1.,2.*w/a);
}
float gap(float s,float interval){return interval*(fract(s/interval+.5)-.5);}

#ifdef NEAR_BOOM
#include "sightline.gdshaderinc"
#endif

void fragment(){
#ifdef NEAR_BOOM
	if(skip_form(FRAGCOORD.xy,form_mask))discard;
	if(blocks_car(VERTEX,CAMERA_POSITION_WORLD,FRAGCOORD.xy,false)) discard;
#endif
	vec3 p=world_p;
	vec3 n=normalize(world_n);
	vec3 ab=abs(n);
	vec3 weights=ab*ab;
	weights=weights*weights;
	weights/=max(.001,dot(weights,vec3(1.)));
	vec3 normal=n;
	int i=slot;
	vec3 base=swatch[i];
	vec3 light=vec3(0.);
	float smoothness=.38;
	float metal=.23;
	float ao=1.;
	float coat=.18;
	float change=.83+seed*.32;
	bool aerie=sector==1 || sector==3;
	vec2 flat_uv=ab.y>.72?p.xz:(ab.x>ab.z?p.zy:p.xy);
	bool jungle=sector==6 || sector==14;
	bool japan=sector==5 || sector==10;
	bool glass=sector==9 || sector==13;
	bool lava=sector==10;
	bool underwater=sector==7 || sector==12;
	bool bed=jungle && motion==64 && i==15;
	if((motion==64 && i==31) || bed){
		// The cup is banked with the deck, so use the local crown of the
		// bed for the moss boundary and a uniform world texel density.
		vec2 chart=p.xz*cast_tile.x+vec2(.079,.126)*p.y;
		if(bed)chart=flat_uv*cast_tile.x+vec2(.012,.031)*dot(p,vec3(.17,.61,.475));
		vec3 patch=texture(cast_albedo,chart).rgb;
		vec3 arm=texture(cast_arm,chart).rgb;
		vec2 d=(texture(cast_normal,chart).xy-.5)*cast_tile.z;
		vec3 grain=texture(fields,chart*1.17).rgb;
		float biome=dot(patch,vec3(.2126,.7152,.0722))*cast_tile.y;
		float moss_layer=smoothstep(.03,1.02,grain.r*.413+grain.b*.316+biome*.27+.16*local_p.y-.25);
		float root=1.-smoothstep(.68,1.61,local_p.y);
		// The helical trough wraps around several floors. Growth depends on
		// the local slope and damp patches, independent of absolute height.
		if(bed){
			float dew=texture(fields,chart*.227).r;
			moss_layer=smoothstep(.327,.885,.257*grain.b+.417*dew+.236*biome+.146*ab.y);
			root=.67*(1.-ab.y);
		}
		vec3 loam=mix(vec3(.015,.021,.009),vec3(.092,.066,.029),clamp(biome*.636,.0,1.));
		vec3 cushion=mix(vec3(.006,.067,.017),vec3(.113,.342,.038),smoothstep(.17,1.97,biome));
		base=mix(loam,cushion,moss_layer*.92)*(.333+.667*arm.r)*(1.-.52*root);
		ao=.19+.81*arm.r;
		vec3 slope=vec3(d.x,.079*d.x+.126*d.y,d.y);
		if(bed){
			slope=ab.y>.72?vec3(d.x,0.,d.y):(ab.x>ab.z?vec3(0.,d.yx):vec3(d,0.));
			slope*=1.24;
			base*=1.13;
			light=base*(.061+.086*moss_layer);
		}
		normal=normalize(n+slope-dot(n,slope)*n);
		coat=.019;
		metal=.0;
		smoothness=.48+.426*arm.g;
		if(bed){
			coat=.092+.129*moss_layer;
			smoothness-=.157*moss_layer;
		}
	} else if(motion>=18 && (i==13 || i==34)){
		vec2 layer=vec2(flat_uv.x,p.y)*vec2(.269,.053);
		vec4 growth=texture(strata,layer);
		vec4 fine=texture(sediment,layer*4.);
		vec4 wood=texture(fields,layer*vec2(4.,1.)+growth.b*.051);
		float bark_grain=smoothstep(.35,.76,growth.b*.52+growth.g*.14+wood.g*.41);
		base=mix(vec3(.036,.012,.008),vec3(.39,.17,.057),bark_grain)*(.63+.784*fine.b);
		vec3 t=normalize(abs(n.y)>.9?cross(n,vec3(0.,0.,1.)):cross(n,vec3(0.,1.,0.)));
		normal=normalize(n+t*(.31*(growth.r-.5)+.46*(wood.r-.5))+cross(n,t)*.22*(fine.g-.5));
		smoothness=.63+.12*wood.a;
		metal=.017;
		coat=.13;
	}else if(motion==13 || motion==61){
		// Irregular facets, bright fresh chips, a dark blanket of impact
		// dust in depressions and a few exposed metallic seams.
		vec3 regolith=stone_space(fields,p);
		vec4 broad=triplanar(strata,regolith*.031,weights);
		vec3 q=regolith*.041+.021*(broad.bgr-.5);
		vec4 pit=triplanar(fracture,q,weights);
		vec4 grain=triplanar(sediment,regolith*.163,weights);
		vec4 x=texture(bedding,q.zy*.513);
		vec4 y=texture(bedding,q.xz*.513);
		vec4 z=texture(bedding,q.xy*.513);
		vec4 plate=x*weights.x+y*weights.y+z*weights.z;
		vec3 ridge=vec3(0.,x.yx-.5)*weights.x+vec3(y.x-.5,0.,y.y-.5)*weights.y+vec3(z.xy-.5,0.)*weights.z;
		ridge-=n*dot(n,ridge);
		float pit_floor=clamp(UV2.x,0.,1.);
		float crack=smoothstep(.33,.786,pit.b);
		float core=smoothstep(.31,.744,plate.b*.63+.36*broad.b+.136*(grain.a-.5));
		float ore=smoothstep(.55,.844,.5*pit.a+.41*broad.b+.25*plate.b)*smoothstep(.05,.81,plate.a);
		vec3 basalt=mix(vec3(.045,.044,.058),vec3(.105,.068,.061),seed);
		vec3 mineral=mix(vec3(.251,.274,.306),vec3(.486,.24,.086),seed);
		float face=clamp(smoothstep(.797,1.226,-UV2.y)-.45*pit_floor,0.,1.);
		base=mix(basalt,mineral,core*.352+.58*ore);
		if(motion==61){
			float iron=clamp(.31*core+.21*ore+.41*plate.b+.286*grain.a,0.,1.);
			vec3 lava=mix(vec3(.029,.012,.014),vec3(.476,.136,.036),iron);
			float dust=smoothstep(.376,.972,n.y)*smoothstep(-52.,-19.,p.y);
			vec3 sand=mix(vec3(.189,.047,.021),vec3(.451,.242,.134),core*.57+ore*.26);
			base=mix(lava,sand,dust*.706)*(.72+.38*smoothstep(-47.,-24.,p.y));
		}
		base*=(.446+.56*plate.a+.483*grain.a)*(.611+.57*face)*(1.-.586*crack);
		vec3 a=normalize(abs(n.y)>.96?cross(n,vec3(0.,0.,1.)):cross(n,vec3(0.,1.,0.)));
		vec3 b=cross(n,a);
		vec2 bump=(pit.rg-.5)*.49+(broad.rg-.5)*.88+(grain.rg-.5)*.57;
		normal=normalize(n+bump.x*a+bump.y*b+1.481*ridge);
		coat=.008;
		smoothness=clamp(.65+.25*pit.a-.44*ore,.26,.95);
		metal=.127+.58*ore;
		ao=(.85+.149*face-.42*pit_floor)*(.61+.39*plate.a);
	}else if(terrain || i==14 || i==15 || i==16 || i==17 || i==25 || i==36){
#include "minerals.gdshaderinc"
	} else if(motion==33 && sector==3 && i==10 && UV2.x>.0){
		// Eight growth stages share one atlas. Reserve the integer part of
		// U for the age so each blade remains a single colour in motion.
		vec2 chart=vec2(fract(UV2.x),-UV2.y);
		vec3 blade=texture(ivy_color,chart).rgb;
		vec2 slope=texture(ivy_normal,chart).rg*2.-1.;
		n=normalize(n);
		normal=normalize(n+growth_gradient(p,n,chart,vec2(slope.x,-slope.y))*1.36);
		float fresh=clamp(floor(UV2.x)/7.+.158*(seed-.5),0.,1.);
		float edge=clamp(1.-abs(dot(NORMAL,VIEW)),0.,1.);
		float vein=smoothstep(.182,.534,blade.r+.11*blade.g);
		vec3 tone=mix(vec3(.104,.484,.69),vec3(.682,1.22,.457),fresh);
		base=blade*tone+vein*mix(vec3(.037,.082,.046),vec3(.128,.104,.033),fresh);
		float shade=smoothstep(19.34,20.36,local_p.z);
		ao=.694+.288*shade;
		light=base*(.029+.142*edge*edge+.031*shade);
		smoothness=.217+.539*texture(ivy_roughness,chart).r;
		metal=.0;
		coat=.092;
	} else if(motion==33 && sector==3 && i==11 && UV2.x<-.5){
		float sprout=smoothstep(19.31,20.41,local_p.z);
		base=mix(vec3(.053,.081,.013),vec3(.168,.278,.043),sprout);
		metal=.0;
		coat=.032;
		smoothness=.62;
	} else if(i==10 || i==11 || i==31 || i==12 || i==13 || i==34){
		vec3 gr=texture(fields,flat_uv*vec2(.19,.125)).rgb;
		float veins=smoothstep(.44,.55,abs(sin(flat_uv.x*18.+gr.g+.82*flat_uv.y)));
		if(i==13 || i==34){
			vec4 grit=texture(strata,flat_uv*vec2(.41,.058));
			base*=.24+grit.b+gr.r*.46;
		}else{
			base*=change*(.47+.41*gr.g+.72*gr.r+.12*veins);
			light=base*(.076+.12*gr.g);
		}
		smoothness=.47+gr.r*.24;
		metal=.014;
	} else if(i==6 || i==7 || i==8 || i==9 || i==23 || i==29 || i==37){
		light=base*(i==23?1.73:2.41);
		if(i==7)light*=.61+.62*smoothstep(.55,.9,sin(wind*4.+seed*7.23));
		if(i==37)light*=1.+.27*sin(wind*1.91+p.y*.47);
		metal=.17;smoothness=.24;
	} else if(motion==67 && i==28){
		// In the canyon the cooling tower fills the view from the jump.
		// Wrap casting courses around its taper, independent of world
		// orientation. Keep the angular seam out of the texture gradients.
		float h=local_p.y;
		float arc=atan(local_p.z,local_p.x)*.15915494;
		vec2 chart=vec2(arc*12.,-h*.078);
		vec2 dx=dFdx(chart),dy=dFdy(chart);
		dx.x-=12.*round(dx.x/12.);
		dy.x-=12.*round(dy.x/12.);
		// Stagger prefabricated sections and offset each piece of the
		// concrete scan. The large wash continues over all their joints.
		vec2 sections=vec2(chart.x*1.5+floor(chart.y*2.)*.5,chart.y*2.);
		float m=hash(floor(sections)+seed);
		vec2 uv=chart+vec2(.78*m,fract(16.42*m));
		vec3 slab=textureGrad(cast_albedo,uv,dx,dy).rgb;
		vec3 arm=textureGrad(cast_arm,uv,dx,dy).rgb;
		vec2 slope=textureGrad(cast_normal,uv,dx,dy).rg*2.-1.;
		vec2 face=abs(fract(sections)-.5);
		float aa=clamp(2.*length(abs(dx)+abs(dy)),.002,.28);
		float seams=smoothstep(.486-aa,.5+aa,max(face.x,face.y))*(1.-smoothstep(.049,.198,aa));
		vec2 radial=normalize(local_p.xz)*.207+seed;
		vec3 soot=texture(fields,radial+vec2(.0013,-.0031)*h).rgb;
		float stains=texture(fields,vec2(arc*7.+seed,h*.0074)).r;
		float run=smoothstep(.4,.715,.66*stains+.56*soot.g+.12*slab.b-.12*arm.r);
		float tone=clamp(dot(slab,vec3(.2126,.7152,.0722))*cast_tile.y,.53,1.64);
		vec3 stoneware=mix(vec3(.168,.153,.149),vec3(.39,.412,.426),soot.b);
		float stripe=1.-smoothstep(1.11,1.27,abs(h+64.4));
		stripe+=1.-smoothstep(.21,.41,abs(h+68.3));
		stoneware=mix(stoneware,vec3(.94,.219,.039),stripe*smoothstep(.15,.43,soot.g+.37*slab.g));
		base=stoneware*(.82+.24*tone+.15*(m-.5))*(1.-.41*run-.389*seams);
		base=mix(base,vec3(.273,.102,.049)*(.57+.82*soot.r),.62*smoothstep(59.,109.,-h+23.*(soot.g-.5)));
		ao=arm.r*(1.-.37*seams);
		metal=.056;
		smoothness=.53+.274*arm.g;
		coat=.046;
		vec3 tangent=normalize(cross(n,vec3(0.,1.,0.)));
		normal=normalize(n+.576*(slope.x*tangent+slope.y*cross(tangent,n)));
	} else if((motion==7 || motion==24) && i==18){
		float edge=pow(1.-abs(dot(normalize(NORMAL),normalize(VIEW))),2.);
		base=mix(vec3(.016,.043,.066),vec3(.185,.53,.74),edge);
		light=vec3(.021,.036,.048)+vec3(.028,.102,.164)*smoothstep(.0,4.7,local_p.y);
		smoothness=.127;
		metal=.32;
		coat=.96;
	} else if(i==18 || i==27 || i==26){
		vec2 map=flat_uv*vec2(.204,.345);
		float h=hash(floor(map)+seed);
		vec2 f=abs(fract(map)-.5);
		float grid=line(f.x-.5,.023)+line(f.y-.5,.032);
		float slat=line(f.y-.24,.014);
		float active=smoothstep(.57,.74,h);
		if(aerie){
			// Deep aquarium glass with warm interior floors, mullions and
			// strips of metallic blinds suspended behind the facade.
			vec2 bay=flat_uv*vec2(.475,.321);
			float screen=1.-smoothstep(.26,.64,length(fwidth(bay)));
			float frame=max(line(gap(bay.x,1.),.026),line(gap(bay.y+.14,1.),.061));
			float tilt=dot(normalize(NORMAL),normalize(VIEW));
			float blind=line(gap(bay.y,1./11.),.023)*smoothstep(.29,.64,fract(bay.y));
			blind*=1.-smoothstep(.018,.138,fwidth(bay.y));
			float v=hash(floor(bay)+1.4*seed);
			vec3 glaze=mix(vec3(.014,.059,.139),vec3(.051,.31,.39),v*.63+.28*ab.y);
			base=mix(glaze,vec3(.1,.118,.145),frame*screen);
			base+=.31*vec3(.34,.58,.74)*blind*v+.087*pow(1.-abs(tilt),3.);
			grid=frame*screen;
			slat=blind;
			active*=.15+.72*smoothstep(.72,.86,v)*screen;
			active+=.094*(1.-screen);
		}
		base=mix(base*(.55+.48*h),vec3(.085,.1,.132),clamp(grid+slat,0.,1.));
		light=mix(vec3(.014,.27,.39),vec3(1.,.62,.24),step(.88,h))*active*clamp(1.-grid-slat,0.,1.);
		smoothness=.118+.19*grid;
		metal=.49;
		coat=.97;
	}else{
		vec4 gr=texture(wear,flat_uv*.117);
		vec2 cell=flat_uv/vec2(4.5,2.6);
		float chip = hash(floor(cell));
		float sx=gap(flat_uv.x+2.25,4.5);
		float sy=gap(flat_uv.y+1.3,2.6);
		float seam=max(line(sx,.018),line(sy,.021));
		float bolt=line(length(abs(vec2(sx,sy))-.15),.041);
		metal=(i<=5 || i==22 || i==24 || i==32)?.55:.16;
		if(sector==0 && (i==22 || i==3 || i==28)){
			base*=.63;
			metal=.27;
		}
		if(aerie && (i==1 || i==3 || i==22 || i==28)){
			// Broad pearl panels have lap seams, inspection fasteners,
			// recessed ventilation slots and slight rain streaks.
			vec2 q=flat_uv/vec2(8.42,5.63);
			q.x+=.51*mod(floor(q.y),2.);
			float fade=1.-smoothstep(.06,.274,max(fwidth(p.y)/6.,length(fwidth(flat_uv))*.102));
			vec2 d=fract(q)-.5;
			float a=hash(floor(q)+.37);
			float seam2=max(line(abs(d.x)-.5,.008),line(abs(d.y)-.5,.012));
			float vents=step(.51,a)*line(d.y+.245,.111)*line(d.x-.03,.294);
			float fin=line(gap(d.y,.044),.012);
			float detail=smoothstep(.027,.047,fwidth(q.y));
			float holes=vents*mix(fin,.56,detail);
			float tint=.81+.18*a+.08*gr.a;
			float falloff=(texture(fields,flat_uv*vec2(.17,.013)).r-.37)*.45;
			vec3 pearl=i==3?vec3(.421,.497,.533):vec3(.764,.769,.719);
			base=mix(base,pearl,tint*.74)*(.88+.21*gr.a-falloff);
			base*=1.-(.61*seam2+holes*.799)*fade;
			base=mix(base,vec3(.986,.323,.061),line(d.x-.39,.012)*step(.87,a)*line(d.y+.212,.134)*fade);
			metal=.44;
		}
		if(i==19 || i==20 || (i==28 && !aerie)){
			vec4 dust=texture(sediment,flat_uv*.18);
			base*=.54+.34*dust.r+.52*dust.b;
			metal=.065;
		}
		base*=(.89+.14*gr.b+.095*(chip-.5))*(1.-.4*seam-.36*bolt);
		smoothness=.238+.238*gr.a+.105*seam+.26*(1.-metal);
		coat=.32;
		if(i==3 || i==22 || i==1)base*=.94+.08*change;
	}
	if((sector==8 || sector==11) && (i==19 || i==20)){
		// Offset stone coursing with eroded mortar, chips and darker seams.
		vec2 uv=flat_uv/vec2(4.27,1.98);
		vec4 grit=texture(sediment,flat_uv*.38);
		vec4 worn=texture(strata,flat_uv*vec2(.127,.28));
		uv+=.031*(grit.xy+1.23*worn.xy-1.11);
		float fade=1.-smoothstep(.043,.31,length(fwidth(uv)));
		uv.x+=floor(uv.y)*.5;
		vec2 from_edge=.5-abs(fract(uv)-.5);
		float variation=hash(floor(uv));
		float dist=min(from_edge.x*2.15,from_edge.y);
		float inset=1.-smoothstep(.003,.035,dist);
		float joint=1.-smoothstep(.003,.009,dist);
		float stain=.41*grit.b+.37*worn.b+.24*texture(fields,p.xz*.022+p.y*.016).r;
		vec3 limestone=mix(vec3(.33,.171,.071),vec3(.82,.584,.324),stain);
		if(i==20)limestone*=vec3(.65,.53,.42);
		base=limestone*(.76+.18*grit.b+.31*variation)*(1.-(.34*joint+.31*inset)*fade);
		vec3 t=normalize(abs(n.y)>.96?cross(n,vec3(0.,0.,1.)):cross(n,vec3(0.,1.,0.)));
		vec3 v=cross(n,t);
		vec2 bump=.57*(grit.rg-.5)+.46*(worn.rg-.5);
		bump+=sign(fract(uv)-.5)*smoothstep(vec2(.45),vec2(.5),abs(fract(uv)-.5))*.29*fade;
		normal=normalize(n+t*bump.x+v*bump.y);
		smoothness=.68+.16*stain;
		metal=.019;
		coat=.029;
		ao=1.-.52*inset*fade;
	}
	if(motion==25 && i==27){
		light=vec3(.006,.17,.27);
		base=vec3(.008,.127,.165);
	}
	if(motion==26 && i==4){
		base=vec3(.52,.026,.008)*(.63+.45*texture(wear,flat_uv*.31).a);
		smoothness=.234;
		metal=.28;
	}
	if(motion==27 && (i==5 || i==4 || i==28 || i==2 || i==21)){
		// Hand-polished inlays. No sheet-metal seams across the faces.
		vec3 finish=swatch[i];
		vec3 worn=triplanar(sediment,p*.18,weights).rgb;
		float mineral=texture(fields,local_p.xy*.071).r;
		float polish=smoothstep(.31,.73,worn.b*.51+mineral*.52);
		if(i==28)finish=vec3(.79,.49,.249);
		if(i==5)finish=mix(vec3(.58,.236,.047),vec3(.997,.658,.218),polish);
		if(i==4)finish=vec3(.357,.121,.026);
		base=finish*(.71+.439*worn.b+.052*mineral);
		smoothness=i==28?.53:.226+.15*worn.b;
		metal=(i==5 || i==4)?.69:(i==28?.015:.376);
		light=base*(i==5?.11:.026);
		coat=(i==28?.084:.52);
	}
	if(motion==9 && (i==32 || i==23)){
		vec2 cells = local_p.xy*vec2(8.1,8.17);
		float pixels = 1.-smoothstep(.21,.49,length(fract(cells)-.5));
		float leds = mix(pixels,.61,smoothstep(.15,.83,length(fwidth(cells))));
		float wave = .5+.5*cos(wind*4.8-local_p.x+seed*3.);
		vec3 arrow_colour = sector==0||jungle||sector==8||sector==11||sector==5||sector==10?vec3(.19,1.,.049):(glass||underwater?vec3(.07,.81,1.):vec3(1.,.47,.014));
		light=i==23?arrow_colour*(.56+leds*2.15+wave*.88):vec3(.01,.026,.057)*leds;
		base=i==23?arrow_colour*.21:vec3(.005,.012,.018);
		smoothness=.305;
	}
	if(motion==44 && i==12){
		float t=local_p.z+21.;
		vec2 uv=vec2(.5+sign(local_p.x)*gap(t,30.4)/29.7,.5-(local_p.y-1.42)/6.03);
		vec2 score=vec2(uv.x,clamp(uv.y,.0,1.));
		vec3 art=texture(title_panel,score).rgb;
		float mask=1.-smoothstep(.495,.508,abs(uv.y-.5));
		float grille=line(gap(local_p.y,.24),.036);
		float sweep=pow(max(.0,sin(.074*t-wind*1.77)),5.);
		float chevron=step(.24,fract((t-.24*abs(local_p.y-1.42))*.15));
		vec3 paint=vec3(.429,.009,.021)*(.84+.21*chevron+.31*sweep);
		base=mix(paint,art,mask)*(.89-.21*grille);
		light=base*(.48+.38*sweep);
		smoothness=.29;
		metal=.36;
		coat=.7;
	}
	if(motion>=41 && motion<=43){
		if(i==35){
			vec2 uv=vec2(.5-local_p.z/49.2,.5-(local_p.y-26.17)/10.);
			vec3 tint=motion==43?texture(nitro_panel,uv).rgb:texture(title_panel,uv).rgb;
			vec2 surface=uv*vec2(206.,41.);
			float lens=smoothstep(.18,.49,length(fract(surface)-.5));
			float gate=1.-smoothstep(.15,.83,length(fwidth(surface)));
			float wave=.5+.5*cos(wind*2.7+uv.x*9.4-uv.y+seed*3.);
			base=tint*(.456-.128*gate*lens);
			light=tint*(.5+.244*wave)*(1.-.33*gate*lens);
			metal=.17;
			coat=.61;
			smoothness=.29;
		}
		if(motion>=42 && local_p.y< -11.81){
			bool cold=motion==43;
			vec3 pigment=cold?vec3(.011,.394,1.):vec3(1.,.347,.004);
			float lum=.55+.79*pow(.5+.5*cos(local_p.z*.381-wind*3.1),2.);
			if(i==6 || i==8){
				base=pigment*.35;
				light=pigment*(2.33+lum);
			} else if (i==27 || i==4){
				vec2 row=local_p.zy*vec2(.36,4.7);
				float gap_light=line(gap(row.y,1.),.2);
				base=pigment*.27;
				light=pigment*(.337+.212*lum+.173*gap_light);
			}
		}
	}
	if(motion==33 && i==35){
		vec2 uv=vec2(UV2.x,-UV2.y);
		float phase=fract(wind*.118+(partner!=0?.127:seed));
		float wipe=1.-smoothstep(.0,.107,abs(phase-.54)+.028*(uv.y-.5));
		float show=smoothstep(.409,.471,phase)*(1.-smoothstep(.879,.914,phase));
		if(partner==2)show=1.-show;
		float line_pitch=uv.y*82.;
		float raster=.72+.28*smoothstep(.23,.66,fract(line_pitch));
		raster=mix(raster,.867,smoothstep(.14,.81,fwidth(line_pitch)));
		float pixel=pow(.5+.5*cos(uv.x*111.*TAU),2.);
		float dots=1.-.18*pixel*(1.-smoothstep(.46,1.3,111.*fwidth(uv.x)));
		vec3 ad=texture(title_panel,uv).rgb;
		vec3 title=texture(nitro_panel,vec2(uv.x,clamp((uv.y-.5)*3.2+.5,0.,1.))).rgb;
		title+=vec3(.009,.058,.158)*smoothstep(.11,.49,abs(uv.y-.5));
		float scan=pow(max(0.,cos((uv.y+seed-wind*.224)*TAU)),16.);
		vec3 signal=mix(ad,title,show)*raster*dots;
		base=vec3(.004,.012,.026);
		light=signal*(1.56+.17*scan)+vec3(.016,.052,.109)*(.59+scan+wipe);
		metal=.188;
		coat=.511;
		smoothness=.23;
	}
	if(motion>=10 && motion<15 && i==35){
		vec2 uv;
		if(motion==10){
			uv = vec2(local_p.x/13.28+.5, .5-(local_p.y-10.05)/2.69);
		} else if(motion==14){
			uv = vec2(local_p.x/29.15+.5,.5-(local_p.y-19.21)/5.91);
		} else {
			uv = vec2((local_p.x+(motion==11?7.61:-7.61))/14.14+.5,.5-(local_p.y-6.86)/2.91);
		}
		// Give the front sign a crisper mip while letters are resolvable.
		// Blend back to the usual filter before the strokes become subpixel.
		float bias=-.72*(1.-smoothstep(.032,.086,fwidth(uv.y)));
		vec3 art = motion==12 ? texture(nitro_panel,uv,bias).rgb : texture(title_panel,uv,bias).rgb;
		art=max(vec3(.0),art*1.092-.017);
		if(motion==14)art=mix(vec3(.008,.066,.204),vec3(.43,.64,.79),smoothstep(.025,.68,art.r));
		vec2 cell=uv*vec2(178.,36.);
		float pixels = 1.-smoothstep(.335,.513,length(fract(cell)-.5));
		float leds = mix(pixels,.68,smoothstep(.15,.83,length(fwidth(cell))));
		float glint=1.-smoothstep(.0,.11,abs(uv.x-fract(wind*.21+seed)*2.+.5+uv.y*.121));
		base = art*.17;
		light = art*(.846+1.028*leds+.628*glint) + vec3(.003,.007,.015)*leds;
		smoothness=.42;
		metal=.214;
		coat=.43;
	}
	if(motion==15){
		float roof=smoothstep(.8,.96,abs(n.y));
		float storey=line(gap(p.y,4.7),.53);
		float pane=hash(floor(flat_uv*vec2(.31,.185)));
		base=mix(base,vec3(.063,.157,.21)*(.68+.53*pane),(.71-.32*storey)*(1.-roof));
		base*=.59+.33*texture(fields,p.xz*.0033).r;
		light+=vec3(.015,.033,.048);
		smoothness=.63;
		coat=.04;
	}
	if(motion==20){
		// Insulated hull panels, grilles and high windows.
		if(i==36){
			vec2 port=local_p.zy*.021;
			float a=texture(fields,port+wind*.004).r;
			float b=texture(fields,port.yx*3.36+vec2(.72,.04*a)).g;
			float gas=smoothstep(.18,.86,a*.61+b*.46);
			base=vec3(.073,.233,.31);
			light=mix(vec3(.135,.413,.48),vec3(.973,1.66,1.38),gas);
			smoothness=.093;
			metal=.26;
			normal=n;
		} else if(i==4 || i==24 || i==26 || i==0){
			float seam=max(line(gap(local_p.z,6.42),.038),line(gap(local_p.y,2.4),.027));
			float stain=texture(fields,local_p.zy*vec2(.047,.031)).r;
			base*=.59+.47*stain;
			base*=1.-.44*seam;
			if(i==4 || i==24)light+=base*.41;
			if(i==26 || i==0)light+=base*vec3(.047,.178,.41);
			smoothness=.38-.093*stain;
		}
	}
	if(motion==23){
		if(i==8)light=vec3(.678,.205,.049);
		if(i==24 || i==4)light=vec3(.13,.041,.013);
	}
	if(motion==21){
		float h=smoothstep(81.,94.,local_p.y);
		float mixin=sin(wind*4.3+seed*6.28+local_p.x*1.6);
		light=mix(vec3(5.,2.05,.08),vec3(3.4,.056,.003),h)*(.92+.26*mixin);
	}
	if(motion==22){
		float silt=texture(fields,local_p.xz*.023+local_p.y*.017).r;
		float slow=texture(fields,local_p.xy*.012-local_p.z*.044).g;
		float fade=.61+.24*silt+.27*slow;
		light=vec3(.005,.017,.024)*fade;
		if(i==18){
			vec2 face=vec2(local_p.x+local_p.z,local_p.y);
			float row=hash(floor(face/vec2(2.19,4.24)));
			float frame=line(gap(face.x,2.19),.13);
			float pane=step(.24,row);
			base=mix(vec3(.014,.081,.13),vec3(.097,.284,.363),pane*row);
			base=mix(base,vec3(.48,.62,.56),frame);
			light+=vec3(.033,.098,.14)*(frame+pane*.93*slow);
			smoothness=.31;
		}
		base*=vec3(.56,.84,.93)*fade;
	}
	if(motion==30 && i==37){
		// Refractory glass reveals a moving stream of slag in the cooling arch.
		vec2 uv=vec2(local_p.x+.39*local_p.y*sign(local_p.x),local_p.z-.63*local_p.y);
		vec4 swirl=texture(fields,uv*.083+vec2(.073,.021)*wind);
		vec4 slag=texture(fracture,uv*.11+vec2(.127,-.038)*wind+.28*(swirl.gr-.5));
		float warmth=smoothstep(.16,.88,.62*swirl.b+.72*slag.b+.23*slag.a);
		float rim=1.-clamp(abs(dot(VIEW,normalize(NORMAL))),0.,1.);
		base=mix(vec3(.113,.023,.009),vec3(.69,.06,.008),warmth);
		light=mix(vec3(.38,.041,.002),vec3(3.43,.68,.018),warmth*warmth)+vec3(.36,.09,.014)*rim;
		smoothness=.2;
		metal=.14;
		coat=.67;
	}
	if(motion==40){
		vec2 radial=local_p.xz;
		float radius=length(radial);
		float bearing=atan(radial.y,radial.x+.00001)*.15915494;
		float pulse=pow(.5+.5*cos(31.4159*bearing-3.85*wind+seed*3.1),4.);
		if(i==8 || i==5){
			float lamps=smoothstep(.47,.79,fract(bearing*162.+wind*1.41));
			float energy=i==8?1.44+.364*lamps+pulse*.591:.36;
			light=vec3(1.44,.564,.033)*energy;
			base=vec3(.934,.439,.017);
			metal=.472;
			coat=.837;
		} else if(i==26 || i==18){
			float rib=max(line(gap(bearing*44.,1.),.043),line(gap(local_p.y,2.38),.052));
			float v=hash(floor(vec2(bearing*44.,local_p.y/2.38)));
			vec3 atmosphere=mix(vec3(.026,.078,.297),vec3(.096,.468,.664),v);
			base=atmosphere*(.81-.66*rib);
			light=atmosphere*(.638+.47*v)*(1.-rib);
			smoothness=.117;
			metal=.321;
			coat=.921;
		} else if(i==0 || i==4 || i==2 || i==21){
			vec2 freq=vec2(bearing*72.,radius*.48);
			float seam=max(line(gap(freq.x,1.),.018),line(gap(freq.y,1.),.013));
			base*=.91-.28*seam;
			metal=.685;
			light=base*vec3(.074,.131,.217);
			coat=.629;
			smoothness=.236;
		}
	}
	if(motion==49){
		float t=texture(fields,flat_uv*.036+local_p.z*.014).r;
		float flare=pow(max(0.,cos(atan(local_p.x,local_p.y+.001)*8.-.046*local_p.z)),4.);
		vec3 iceglow=vec3(.033,.137,.376)*(.256+.57*t+.36*flare);
		if(i==26){
			vec3 tint=texture(fracture,flat_uv*.019).rgb;
			base=mix(vec3(.051,.158,.29),vec3(.236,.478,.54),tint.g);
			light=iceglow*(.136+.71*tint.b);
			metal=.193;
			coat=.61;
			smoothness=.306;
		}else if(i==16){
			light=light*.39+iceglow*.52;
			base*=.69;
		}else{
			base*=vec3(.21,.32,.49);
			light+=iceglow*vec3(.142,.046,.069);
		}
	}
	if(motion==50 || motion==51 || motion==52){
		float bearing=atan(local_p.x,local_p.y+.00001)*.15915494;
		float rim=length(local_p.xy);
		float span=-local_p.z;
		vec2 panel=vec2(48.*bearing,span*.16667+rim*.138);
		float visibility=1.-smoothstep(.096,.721,length(fwidth(panel)));
		vec2 d=.5-abs(fract(panel)-.5);
		float gap_width=max(line(d.x,.009),line(d.y,.011))*visibility;
		vec4 scuff=texture(wear,flat_uv*.116);
		vec4 grit=texture(fields,vec2(bearing*29.,span*.118+rim*.21));
		float worn=.72*scuff.r+.28*grit.b;
		float shop=1.-smoothstep(.6,21.,abs(gap(span-460.,55.6)));
		float weld=hash(floor(panel));
		vec3 blue=vec3(.053,.21,.56);
		if(i==1 || i==22 || i==3 || i==0){
			base=mix(vec3(.148,.231,.327),vec3(.694,.796,.879),weld*.271+.63*worn);
			if(i==0)base*=vec3(.188,.234,.29);
			else if(i==3)base*=.63;
			base*=1.-.73*gap_width;
			float grooves=line(gap(panel.y*2.,1.),.015)*.32;
			float grime=texture(fields,flat_uv*vec2(.047,.149)).b;
			base*=.552+.125*grime+.187*scuff.r-grooves*visibility;
			ao=1.-.491*gap_width;
			smoothness=.265+.266*worn;
			metal=(i==3 || i==0)?.59:.21;
			coat=.32;
			light=base*blue*(.34+.42*shop+.238*grit.r);
			vec3 t=normalize(abs(n.y)>.96?cross(n,vec3(0.,0.,1.)):cross(n,vec3(0.,1.,0.)));
			vec2 ridge=smoothstep(vec2(.463),vec2(.5),abs(fract(panel)-.5))*sign(fract(panel)-.5);
			vec2 bump=.134*(scuff.rg-.5)+.172*ridge*visibility;
			normal=normalize(n+t*bump.x+cross(n,t)*bump.y);
		}else if(i==24 || i==7){
			float stripes=smoothstep(.382,.406,fract(72.*bearing+.128*rim-.061*span));
			base=mix(vec3(.011,.013,.021),vec3(.936,.416,.012),stripes);
			light=base*.36;
			smoothness=.35;
			metal=.35;
		}else if(i==9 || i==6){
			light=i==6?vec3(.139,1.13,3.28):vec3(.84,1.36,2.1);
		}
	}
	if(motion>=45 && motion<=48){
		// The takeoff and waterline use different reference heights. Sample
		// the plate joints on the actual hull, and salt on a horizontal datum.
		bool dish=motion==45;
		bool vessel=motion==47;
		float radius=length(local_p.xz);
		float heading=atan(-local_p.z,local_p.x+.00001)*.15915494;
		float waterline=1.-smoothstep(-28.,-16.,world_p.y);
		vec2 panel=flat_uv/vec2(8.7,5.6);
		if(dish)panel=vec2(heading*78.,(local_p.y-.548*radius)*.131);
		if(vessel)panel=vec2(local_p.z*.089,atan(local_p.y-1.,local_p.x+.00001)*2.54648);
		vec2 joint=.5-abs(fract(panel)-.5);
		float visibility=1.-smoothstep(.056,.427,length(fwidth(panel)));
		float seam=max(line(joint.x,.006),line(joint.y,.009))*visibility;
		float press=max(line(joint.x,.022),line(joint.y,.024))*visibility;
		float batch=hash(floor(panel));
		vec4 scuff=texture(wear,flat_uv*vec2(.073,.121));
		float stain=texture(fields,flat_uv*vec2(.017,.041)).r;
		float wash=smoothstep(.35,.76,.66*stain+.34*scuff.r);
		if(i==1 || i==22 || i==38 || i==3){
			vec3 shell=vessel?vec3(.558,.694,.863):vec3(.803,.674,.51);
			if(i==3)shell=vec3(.265,.292,.31);
			if(vessel){
				float chine=smoothstep(-1.27,-.88,local_p.y);
				shell=mix(vec3(.021,.065,.133),shell,chine);
			}else if(dish && local_p.y<-34.&&local_p.y>-45.){
				float stripe=smoothstep(-45.,-44.6,local_p.y)*(1.-smoothstep(-36.,-35.84,local_p.y));
				shell=mix(shell,vec3(.632,.085,.027),stripe*step(.61,batch)*.85);
			}
			base=shell*(.73+.185*batch+.137*wash)*(.983-.51*seam-.162*press);
			base*=1.-waterline*.536;
			ao=1.-.565*seam;
			metal=vessel?.487:.278;
			light=vec3(.0);
			smoothness=.264+.123*wash+.096*scuff.b-.13*waterline;
			coat=.92-.411*wash;
			vec3 t=normalize(abs(n.y)>.96?cross(n,vec3(0.,0.,1.)):cross(n,vec3(0.,1.,0.)));
			vec2 ridge=smoothstep(vec2(.453),vec2(.5),abs(fract(panel)-.5))*sign(fract(panel)-.5)*.177;
			vec2 fine=(scuff.rg-.5)*.137+ridge*visibility;
			normal=normalize(n+t*fine.x+cross(n,t)*fine.y);
		}else if(i==6 || i==9){
			light=i==6?vec3(.011,1.12,2.24):vec3(2.18,2.92,4.21);
			base*=.374;
		}else if(i==18 || i==26){
			float sash=max(line(joint.x,.032),line(joint.y,.034));
			vec3 colour=i==26?vec3(.056,.436,1.24):vec3(.024,.131,.207);
			base=colour*.32;
			light=colour*(.72+.35*batch)*(1.-sash);
			smoothness=.092;
			metal=.42;
			coat=1.;
		}else if(i==7){
			base=vec3(.455,.014,.006)*(.77+.35*stain);
			light=vec3(.092,.001,.0);
			smoothness=.28;
			metal=.38;
		}
	}
	if(motion==39){
		// Pressure-resistant ceramic tiles. Work in metres around the
		// shaft so the panel seams follow both curves of the helix.
		float r=max(.001,length(local_p.xz));
		float a=atan(local_p.x,-local_p.z+.00001);
		float count=r<35.?24.:(r>130.?84.:60.);
		vec2 pc=vec2(a*.15915494*count,local_p.y*.27777);
		vec2 coords=abs(fract(pc)-.5);
		float join=max(line(coords.x-.5,.0041),line(coords.y-.5,.008));
		float wear_down=smoothstep(.35,.68,texture(fields,flat_uv*.036).r);
		vec4 grain=texture(wear,flat_uv*.109);
		float salt=1.-smoothstep(-10.,.57,local_p.y+.57*grain.r);
		float channel=hash(floor(pc));
		if(i==6 || i==9){
			light=i==6?vec3(.017,.841,1.94):vec3(1.11,1.54,1.75);
			float row=step(.31,fract(pc.x*4.));
			if(i==6 && r>58.)light*=.506+.69*row;
			base*=.4;
		}else if(i==7){
			if(local_p.y<49. && local_p.y>30.){
				base=vec3(.493,.003,.006);
				light=vec3(.261,.004,.006);
			}
		}else if(i==18 || i==26){
			float sash=max(line(coords.x-.5,.011),line(coords.y-.5,.02));
			float fre=pow(1.-clamp(abs(dot(NORMAL,VIEW)),.0,1.),2.);
			base=mix(vec3(.006,.026,.072),vec3(.034,.312,.362),fre);
			light=vec3(.023,.203,.352)*(.18+.341*channel)*(1.-sash);
			metal=.24;
			smoothness=.113;
			coat=1.;
		}else{
			if(i==1 || i==17 || i==22)base=i==17?vec3(.264,.352,.402):vec3(.528,.62,.714);
			if(i==21)base=vec3(.011,.026,.087);
			if(i==0)base=vec3(.082,.148,.217);
			if(i==3)base=vec3(.286,.337,.433);
			base*=.791+.129*channel+.087*grain.r+.134*wear_down;
			if(i!=2 && ab.y<.89)base*=1.-.548*join;
			base=mix(base,base*vec3(.369,.512,.438),salt);
			light=base*vec3(.027,.066,.132)*(.72+.364*channel);
			metal=i==3?.654:.297;
			smoothness=mix(.389,.109,salt)+.087*grain.g;
			coat=.379+.53*salt;
		}
	}
	// Backlit nursery facade.
	if(motion==55){
  if(i==29){
   float glow=.5+.5*cos(local_p.x*1.56+local_p.z*.66+wind*3.67);
   base=vec3(.152,.115,.726);
   light=vec3(.643,.481,2.13)+vec3(.31,.42,.714)*glow;
  }else if(i==10 || i==23){
   base=i==10?vec3(.074,.36,.006):vec3(.273,.623,.014);
   light=base*1.31;
   metal=.139;
  }else if(i==1 || i==22 || i==3){
   float vent=smoothstep(.57,.811,texture(wear,flat_uv*vec2(.031,.041)).a);
   float skylight=.5+.5*n.y;
   float mural=.5+.5*cos(local_p.z*.23+local_p.y*.049);
   base=base*vec3(.91,.964,.882)*(.76+.17*vent+.071*skylight);
   smoothness=.31+.072*vent;
   light=base*(.083+.103*mural);
   metal=.286;
   coat=.627;
  }
 }else if(motion==56){
  vec2 uv=vec2(local_p.x+local_p.z,local_p.y)*vec2(.024,.0083);
  vec4 foam=texture(fields,uv+vec2(.03,.31)*wind);
  vec4 waves=texture(fields,uv*2.7+foam.rg*.18+vec2(-.087,.55)*wind);
  float fringe=1.-abs(dot(n,normalize(CAMERA_POSITION_WORLD-p)));
  base=vec3(.019,.112,.371);
  light=mix(vec3(.006,.045,.243),vec3(.051,.487,1.59),smoothstep(.24,.81,waves.g*.48+foam.r*.731));
  light+=vec3(.026,.16,.34)*pow(fringe,2.);
  metal=.163;
  smoothness=.21;
  coat=.96;
 }
 if(motion==59){
  float phase=atan(local_p.z,local_p.x+.0001)*3.-wind*2.9;
  if(i==18){
   base=vec3(.014,.108,.319);
   light=vec3(.007,.167,.437)*(.71+.21*local_p.y);
   metal=.56;
   coat=.94;
   smoothness=.109;
  }
  if(i==26 || i==6)light=vec3(.021,.812,1.81)*(.921+.151*cos(phase));
  if(i==27)light=vec3(.003,.128,.16);
  if(i==8)light=vec3(2.612,1.642,.195)*(.79+.19*sin(phase));
  if(i==9)light=vec3(.663,1.911,4.7)*(.86+.14*cos(wind*12.));
 }
	if(motion==60 && i==18){
		// Concentric receiver plates follow the parabolic dish in its own frame.
		vec3 bowl=local_p-vec3(0.,27.,0.);
		vec2 disk=vec2(bowl.x,.7846*bowl.y-.62*bowl.z);
		float arc=atan(disk.y,disk.x+.0001)/6.2831853;
		float r=length(disk);
		float seams=max(line(gap(r-.924,2.17),.091),line(gap(arc*24.,1.),.048));
		float wave=smoothstep(.78,.97,cos(r*.727-wind*1.466+seed*3.16));
		float strength=.66+.062*cos(floor(arc*24.)*2.381+floor(r*.46)*.84);
		base=mix(vec3(.021,.213,.447),vec3(.006,.027,.049),seams);
		light=vec3(.026,.54,1.016)*(strength+.357*wave)*(1.-.91*seams);
		metal=.49;
		coat=.893;
		smoothness=.197;
	}
 if(motion==57 && i==7){
  base=vec3(.69,.017,.007);
  light=vec3(.94,.037,.008);
 }
 if(motion==55 && i==6){
  light=vec3(.173,.59,1.387);
 }
 if(motion==37 && i==23){
		base=vec3(.008,.483,.017);
		light=vec3(.009,.738,.018);
	}
	if(motion==38 && (i==6 || i==29)){
		// Distance to the U-shaped centre of the frontal diffuser. Keep the
		// tiny return strip on the back of the channel a solid colour.
		vec2 delta=max(vec2(abs(local_p.x)-10.63,local_p.y+5.79),vec2(.0));
		float edge=abs(length(delta)-5.79);
		float core=1.-smoothstep(.064,.544,max(edge-.044*fwidth(edge),.0));
		vec3 hue=i==6?vec3(.017,.041,1.):vec3(.966,.002,.412);
		base=hue*(.126+.24*core);
		light=hue*(1.16+1.36*core)+vec3(.36,.343,.337)*core*core;
		if(abs(local_p.z)<1.)light=hue*1.1;
		metal=.14;
		coat=.827;
		smoothness=.165;
	}
	// Recessed quartz lamps set into the hollow side of the furnace
	// collars. A narrow edge remains visible from the next chamber.
	if(motion==66){
		float a=atan(local_p.y,local_p.x)*5.092958;
		float bay=abs(fract(a+.5)-.5);
		float depth=abs(local_p.z);
		float guard=line(bay,.018);
		float rim=line(depth-1.54,.12);
		if(i==6){
			float diffuser=line(depth,.61)*(1.-guard);
			float core=line(depth,.121);
			float edge=smoothstep(1.94,1.98,depth);
			float cover=max(diffuser,max(rim*.782,edge))*(1.-guard);
			base=mix(vec3(.017,.041,.096),vec3(.007,.283,.537),cover);
			light=vec3(.004,.41,1.59)*cover*(1.+.267*core);
			light+=vec3(.019,.086,.181)*exp(-depth*1.41);
			metal=.26;
			smoothness=.19;
			coat=.84;
		}else{
			float radius=length(local_p.xy);
			float bolt=line(length(vec2((bay-.295)*3.25,radius-16.36)),.074);
			base=mix(base,vec3(.025,.038,.061),max(bolt,guard*.79));
			base+=line(bay-.026,.006)*.083;
			light+=vec3(.021,.116,.224)*exp(-abs(radius-14.41)*1.17);
			metal=.47;
			smoothness=.31;
		}
	}
	// Vault's stepped gunmetal walls carry a branching circuit. The
	// broad pieces follow the panel spacing, the smaller ones catch dusk.
	if(motion==62 && (i==1 || i==22 || i==3 || i==28 || i==0)){
		vec2 chart=vec2(abs(local_p.x)>abs(local_p.z)?local_p.z:local_p.x,local_p.y);
		vec2 cell=chart/vec2(8.46,8.67)+.5;
		vec2 part=fract(cell);
		float key=hash(floor(cell));
		float distance_to_bus=min(abs(part.x-.662),abs(part.y-.239));
		float along=part.x>=.662?part.y:1.-part.x;
		float trace=line(distance_to_bus,.014)*step(.39,along)*step(.413,key);
		float mark=line(part.y-.239,.038)*line(part.x-.662,.058)*step(.72,key);
		vec3 casing=mix(vec3(.051,.067,.117),vec3(.243,.267,.301),.27+.54*key);
		if(i==0)casing*=.47;
		base=(base*.12+casing*.89)*(.97-.52*trace);
		smoothness=.324+.174*key;
		metal=.44;
		light+=vec3(1.,.207,.009)*(.039*trace+1.79*mark);
	}
	// Keep the large enamel and stone colour blocks. Only the cast
	// surfaces near the player pick up wear, small ridges and pitting.
	bool meteor=motion==13 || motion==61;
	bool architecture=motion==0 || motion==15 || motion==22 || motion==33 || motion==39 || motion==45 || motion==46 || motion==62 || motion==66;
	bool facade=i<=3 || i==22 || i==28 || i==32;
	bool temple=(sector==8 || sector==11) && (i==19 || i==20);
	if((meteor || temple || (architecture && facade)) && length(VERTEX)<255.){
		bool top_face=ab.y>.72;
		bool side_face=ab.x>ab.z;
		vec2 uv=flat_uv*cast_tile.x;
		if(!top_face)uv.y*=-1.;
		// Each cast panel starts at a different area of the same PBR
		// scan. Keep the metal trim and courses of limestone aligned.
		vec2 dx=dFdx(uv),dy=dFdy(uv);
		if(architecture && facade && !meteor){
			vec2 bay=floor(flat_uv/vec2(4.5,2.6)+.5);
			float pick=hash(bay+vec2(.43,seed));
			uv+=vec2(pick,fract(7.121*pick));
		}
		vec3 slab=textureGrad(cast_albedo,uv,dx,dy).rgb;
		vec3 arm=textureGrad(cast_arm,uv,dx,dy).rgb;
		vec2 xy=textureGrad(cast_normal,uv,dx,dy).rg*2.-1.;
		vec3 slope=top_face?vec3(xy.x,0.,-xy.y):(side_face?vec3(0.,xy.yx):vec3(xy,0.));
		float scale=(1.-smoothstep(108.,254.,length(VERTEX)))*cast_tile.w;
		float grain_luma=dot(slab,vec3(.2126,.7152,.0722))*cast_tile.y;
		float levels=clamp((grain_luma-1.)*.48,-.35,.27);
		base*=1.+scale*(levels+.23*(arm.r-1.));
		ao*=1.+.65*scale*(arm.r-1.);
		smoothness=clamp(smoothness+.24*scale*(arm.g-.7),.12,.97);
		normal=normalize(normal+cast_tile.z*scale*(slope-n*dot(slope,n)));
	}
	if(underwater && world_p.y < (sector==7?-10.6:-27.6)){
		light+=base*vec3(.04,.31,.52)*ocean_light(p)*max(0.,n.y+.51);
	}
	NORMAL=normalize((VIEW_MATRIX*vec4(normal,0.)).xyz)*(FRONT_FACING?1.:-1.);
	ALBEDO=base;
	EMISSION=light;
	METALLIC=metal;
	ROUGHNESS=smoothness;
	CLEARCOAT=coat;
	CLEARCOAT_ROUGHNESS=.36;
	AO=ao;
}
