uniform int mode = 0;
uniform float wind = 0.;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D strata : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D fracture : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 band : source_color;
uniform sampler2D cast_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cast_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cast_arm : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform vec4 cast_tile = vec4(.0);
uniform sampler2D skin : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D profile : repeat_enable, filter_linear_mipmap_anisotropic;
float line(float d,float w){
	float a=max(.002,fwidth(d)*.69);
	return (1.-smoothstep(w-a,w+a,abs(d)))*min(1.,2.*w/a);
}
float gap(float s,float interval){return interval*(fract(s/interval+.5)-.5);}
void fragment(){
	vec2 p=UV;
	vec4 r=texture(strata,p*.06);
	vec4 ice=texture(fracture,p*.068);
	vec3 gas=texture(fields,p*.021).rgb;
	vec3 ink = band;
	float panel = abs(gap(p.y,12.));
	float col = abs(gap(p.x,7.5));
	float bone = max(line(panel,.28),line(col,.109));
	float contour = max(line(panel-.44,.086),line(col-.28,.043));
	float cove = line(abs(p.x)-16.,.24);
	float gutter = line(abs(p.x)-3.4,.15);
	float stripe = max(max(cove,gutter),line(panel,.14));
	vec3 base = mix(vec3(.041,.062,.105),vec3(.119,.182,.238),gas.r);
	vec3 lit = vec3(.0);
	float rough = .38;
	float metal = .39;
	if(mode==2){
		base=mix(vec3(.01,.023,.074),vec3(.054,.11,.25),gas.r);
		stripe=max(line(abs(p.x)-11.1,.29),max(gutter,line(panel-.85,.051)));
		ink=vec3(.08,.44,1.);
	} else if(mode==4){
		base=mix(vec3(.043,.024,.021),vec3(.21,.21,.23),r.b);
		bone*=.12;
		contour*=.21;
		stripe=cove;
		ink=vec3(.96,.082,.006);
		rough=.78;
	} else if(mode==6){
		base=mix(vec3(.28,.11,.047),vec3(.53,.36,.19),r.b);
		stripe=max(cove,line(abs(p.x)-4.5,.04));
		ink=vec3(1.4,.43,.04);
		rough=.57;
	} else if(mode==7){
		base=mix(vec3(.023,.096,.24),vec3(.19,.51,.74),ice.a+.4*ice.b);
		rough=.16;
		ink=vec3(.081,.68,1.);
	} else if(mode==8){
		base=mix(vec3(.065,.11,.105),vec3(.132,.27,.112),r.b);
		ink=vec3(.175,1.,.04);
	} else if(mode==10){
		// Dark expanded metal, reinforced straps and an alternating run
		// of jade lamps and red-white impact sleeves on the service deck.
		float x=abs(p.x);
		float edge=abs(gap(p.x,7.5));
		float bay=abs(gap(p.y,9.21));
		float collar=max(line(gap(p.y,36.84),.876),line(min(p.y,UV2.x),1.25));
		vec2 grate=vec2(p.x*3.13,p.y*2.83);
		grate.x+=.5*mod(floor(grate.y),2.);
		float diameter=length(fract(grate)-.5);
		float net=(1.-smoothstep(.341,.427,diameter))*(1.-smoothstep(.13,.74,length(fwidth(grate))));
		float shade=mix(.43,1.,smoothstep(.06,.61,gas.g));
		base=mix(vec3(.073,.094,.097),vec3(.004,.006,.014),net)*shade;
		float divider=line(edge,.247);
		float bracing=line(bay,1.05);
		float pipe=line(edge-1.026,.091)*line(x-22.5,4.35);
		bone=max(bracing,divider);
		float corners=max(line(edge-.341,.031),line(bay-1.08,.054));
		contour=max(corners,pipe);
		stripe=line(bay,.298)*(1.-collar);
		ink=vec3(.018,.619,.737);
		vec3 hazard=mix(vec3(.611,.063,.008),vec3(.856,.85,.82),line(gap(p.x,3.),.577));
		float shoulder=1.-smoothstep(.55,.91,bay);
		base=mix(base,hazard,collar);
		bone*=1.-collar;
		contour*=1.-collar;
		float recessed=max(line(bay-.531,.038),line(edge-.25,.035));
		float spec=max(shoulder,divider);
		lit+=hazard*.23*collar+ink*(.034*spec+.069*recessed+.14*exp(-bay*1.14))*(1.-collar);
		lit+=vec3(.004,.033,.016)*shade*gas.r;
		rough=.383;
		vec3 facet=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
		NORMAL=dot(facet,NORMAL)>.0?facet:-facet;
	} else if(mode==15){
		// Low rectangular return tube with curling forward chevrons, a
		// central run of blue luminaires and a darker service recess.
		float x=abs(p.x);
		float ceiling=1.-smoothstep(7.46,7.61,x);
		float core=abs(gap(p.y,6.42));
		float joint=abs(gap(x+3.75,7.5));
		float divider=line(abs(p.x)-2.34,.19);
		float grille=line(core-1.21,.56)*line(gap(x,.314),.094);
		float door=1.-smoothstep(.76,1.1,min(p.y,UV2.x));
		float bevel=max(line(core,.126),line(joint,.151));
		float slot=abs(x-18.47);
		float plate=line(slot,3.98);
		float arrow=line(gap(p.y+slot*.97+wind*1.49,8.314),1.38)*plate;
		float ramp=smoothstep(.0,.781,abs(gap(p.y,12.407)));
		float dot_raster=.79+.21*sin(x*47.7)*(1.-smoothstep(.012,.148,fwidth(x)));
		arrow*=dot_raster;
		base=mix(vec3(.014,.037,.086),vec3(.012,.073,.424),ceiling);
		base=mix(base,vec3(.019,.028,.081),plate);
		base*=.624+.51*gas.g+.122*r.b;
		base=mix(base,vec3(.114,.242,.413),line(x-9.78,.26));
		bone=max(bevel,max(door,.73*divider));
		contour=max(line(joint-.31,.046),line(core-.19,.041));
		lit+=vec3(.006,.026,.148)*ceiling*(.49+.53*gas.g);
		lit+=vec3(.002,.086,.463)*plate*.91;
		lit+=vec3(.006,.74,2.77)*arrow*ramp;
		lit+=vec3(.009,.17,1.19)*line(x,1.97)*(1.-bone)*(.62+gas.g*.56);
		base*=1.-grille*line(x-10.23,1.55)*.71;
		stripe=max(line(x-2.,.052),max(line(x-14.,.119),line(x-22.66,.08)));
		ink=vec3(.019,.84,1.72);
		rough=.267;
		vec3 plane=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
		NORMAL=dot(NORMAL,plane)>.0?plane:-plane;
	} else if(mode>=11){
		// Ceramic heat shields alternate with bolted, chamfered sections.
		float x=abs(p.x);
		float span=abs(gap(p.y,9.6));
		float edge=abs(gap(x+5.625,11.25));
		float endcap=1.-smoothstep(.6,.81,min(p.y,UV2.x));
		float bay=abs(gap(x,11.25));
		float pillar=line(span,.52);
		float joint=max(line(edge,.104),line(span,.058));
		float screws=line(length(vec2(edge-.35,span-.79)),.104);
		float strip=line(x-21.51,2.7);
		float chevrons=smoothstep(.03,.13,gap(p.y+x*.59,2.43));
		float warning=line(x-13.83,.744);
		float vent=line(bay,2.63)*line(span-1.42,.51)*line(gap(x,.533),.169);
		base=mix(vec3(.235,.324,.402),vec3(.683,.714,.68),smoothstep(.07,.96,gas.g*.41+r.b*.83));
		base=mix(base,vec3(.142,.201,.253),line(edge,.63));
		base=mix(base,vec3(.91,.182,.014),max(strip,warning*chevrons));
		base=mix(base,vec3(.033,.043,.058),max(vent,warning*(1.-chevrons)));
		bone=max(max(joint,screws),max(pillar,endcap)*.94);
		contour=max(line(span-.56,.049),line(edge-.221,.024));
		stripe=max(line(x-4.4,.336)*(1.-pillar),line(x-16.35,.248));
		stripe=max(stripe,endcap*line(min(p.y,UV2.x)-.24,.148));
		ink=vec3(.53,.881,1.48);
		lit+=base*max(.028,.25-.008*x)+ink*.108*exp(-abs(x-4.4)*.79);
		rough=.284+.22*r.a;
		if(mode==16){
			// Alternating refractory rings around the mine entrance.
			float sleeve=abs(gap(p.y,5.63));
			float seam=line(sleeve,.11);
			float clamp_band=line(edge,.27);
			base=mix(vec3(.734,.782,.807),vec3(.87,.194,.019),line(sleeve,1.67));
			base*=.59+.33*r.b+.093*ice.a;
			base=mix(base,vec3(.043,.061,.084),clamp_band);
			bone=max(joint*.28,seam);
			contour=max(line(sleeve-.18,.047),line(edge-.29,.031));
			stripe=max(line(edge,.076)*line(sleeve-1.92,.47),line(x-17.08,.12));
			lit=base*.175+ink*.042;
		}
		if(mode==14){
			// Printed ceramic segments and black expansion slots. Match the
			// rings to both collars, including the upper ramp's longer bore.
			float len=p.y+UV2.x;
			float repeat_y=abs(gap(p.y*24./len,8.));
			float fastener=line(abs(gap(x+1.40625,2.8125)),.039);
			float relief=line(repeat_y-.247,.156);
			float recess=line(bay,2.1)*line(repeat_y-1.893,.61);
			float slats=line(gap(x,.41),.115);
			float tab=line(x-21.4,2.09)*line(repeat_y-2.,1.66);
			float end=min(p.y,UV2.x);
			vec3 iron=mix(vec3(.043,.061,.084),vec3(.314,.387,.52),gas.r*.65+r.b*.32);
			base=mix(iron,vec3(.604,.715,.801),line(edge,1.03));
			base=mix(base,mix(vec3(.926,.147,.014),vec3(.803,.674,.552),chevrons),tab);
			base=mix(base,vec3(.023,.037,.067),max(relief,recess*(.31+.69*slats)));
			bone=max(fastener*.62,line(repeat_y,.11));
			contour=max(line(repeat_y-.53,.045),line(edge-1.1,.051));
			stripe=max(line(end-2.57,.156),max(line(x-5.62,.151),line(x-16.874,.21))*(1.-relief));
			ink=vec3(.011,.394,1.12);
			lit=base*.139+ink*(.16*exp(-abs(end-2.17)*.72)+.043*exp(-edge*.91));
			metal=.531;
			rough=.267;
		}else{
			vec3 plane=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
			NORMAL=dot(NORMAL,plane)>.0?plane:-plane;
			// The short elevated galleries have open trusses and deep windows.
			if(mode==13 && min(p.y,UV2.x)>.7 && span>1.18 && edge>.87 && x>5.3 && x<31. &&
					abs(span-bay*.71)>.48)discard;
		}
	}
	#ifdef WINDOW
		base=mix(base,vec3(.025,.205,.28),.41);
		ALPHA=clamp(.19+.067*gas.r+max(bone,contour)+stripe,.15,1.);
		rough=.131;
		if(mode==5){
			ALPHA=clamp(.35+max(bone,contour)+ice.b*.21+stripe,.3,1.);
			lit=vec3(.023,.24,.31)*smoothstep(.19,.65,ice.b+gas.g*.24);
		}
	#endif
	vec2 ripple=mix(vec2(.5),r.rg,mode==4?1.:.26);
	if(mode==0 || mode==2 || mode==6 || mode==7 || mode==14){
		vec2 uv=vec2(p.y,p.x)*cast_tile.x;
		vec3 body=texture(cast_albedo,uv).rgb;
		vec3 patina=texture(cast_arm,uv).rgb;
		vec2 slope=texture(cast_normal,uv).yx-.5;
		float shade=dot(body,vec3(.2126,.7152,.0722))*cast_tile.y;
		base*=1.+cast_tile.w*clamp((shade-1.)*.61,-.3,.29);
		rough+=.19*cast_tile.w*(patina.g-.56);
		ripple+=slope*cast_tile.z*cast_tile.w;
		AO=.76+.24*patina.r;
		if(mode==0 || mode==2){
			float x=abs(p.x);
			// Deep pressed steel panels. Both maps are baked from the same
			// physical die. Their relief, metal clips and painted masks line
			// up even after texture filtering and while banking.
			vec2 section=vec2(p.y/12.+.5,p.x/7.5);
			vec4 colour=texture(skin,section);
			vec4 shape=texture(profile,section);
			float cold=.6+.48*shade;
			float exposure=clamp(2.*colour.x,.0,1.63);
			float index=floor((p.y+6.)/12.)+floor(p.x/7.5)*.51;
			float variant=.88+.16*fract(index*.4161);
			vec3 tile=mode==0?vec3(.273,.474,.687):vec3(.061,.184,.539);
			vec3 panel_tone=mix(base,tile*cold*variant,colour.g*.764);
			base=mix(panel_tone,vec3(.485,.635,.726)*cold,colour.b);
			base*=exposure*(.23+.82*shape.b);
			float dim=(1.-bone)*(1.-stripe);
			float height_gain=.79*dim;
			ripple+=height_gain*(shape.rg-.5);
			rough=mix(rough,shape.a+.07*patina.g,dim);
			metal=mix(.29,.83,colour.b);
			AO*=shape.b;
			float mark=line(x-22.5,.882)*line(gap(p.y+x*.43,3.8),1.03);
			float pin=line(x-21.431,.039)*line(gap(p.y+x*.43,3.8),1.03);
			base=mix(base,vec3(.93,.388,.014)*cold*(.31+.69*shape.b),mark);
			base=mix(base,vec3(.93,.842,.61),pin);
			lit+=vec3(.788,.312,.017)*mark*.19*shape.b;
			lit+=colour.g*vec3(.039,.118,.292)*(.26+.32*gas.b)*shape.b;
			lit+=mix(vec3(.116,.724,1.68),vec3(1.217,.311,.007),step(.714,fract(.245*index)))*colour.a*dim*(1.-mark);
			lit+=vec3(.042,.137,.251)*exp(-abs(x-16.)*1.52)*dim*shape.b;
		}
	}
	base=mix(base,vec3(.046,.052,.059),bone);
	base=mix(base,vec3(.39,.48,.52),contour);
	ALBEDO=mix(base,ink,stripe);
	EMISSION=lit+stripe*ink*(1.71+.38*sin(p.y*.24-wind*2.7));
	METALLIC=metal;
	ROUGHNESS=rough+.16*gas.g;
	NORMAL_MAP=vec3(ripple,1.);
}
