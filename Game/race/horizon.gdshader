shader_type sky;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
uniform sampler2D cloud_bank : hint_default_black, repeat_enable, filter_linear_mipmap;
uniform int sector = 0;
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec3 glow : source_color;
uniform float clouds_cover = .48;
uniform float altitude = .35;
uniform vec3 sunlight = vec3(-0.4,0.12,0.8);
// Read the CC0 regolith in an orthogonal local frame on the hemisphere.
// The position in space stays fixed when a player enters the parallel fork.
uniform bool galaxy=false;
uniform vec4 globe;
uniform vec3 globe_axis;
uniform bool bands;
uniform vec4 luna;
uniform int remote;
uniform vec3 mist : source_color;
uniform vec3 trough : source_color;
uniform vec3 ion : source_color;
uniform float fissure;
uniform sampler2D dust_map : source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D rock_map : hint_normal,repeat_enable,filter_linear_mipmap;



float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float stars(vec2 p) {
	vec2 cell = floor(p);
	float n = hash(cell);
	vec2 offset = vec2(hash(cell+33.8),hash(cell+57.0))*.74+.13;
	vec2 d = fract(p)-offset;
	return smoothstep(.72,1.0,n)*exp(-dot(d,d)*(380.-n*265.))*(.31+5.*pow(n,60.));
}
// Separate the atmosphere, shaded sphere and ring plane. In a roll the
// rings must pass in front of one limb and disappear behind the other.
vec3 world(vec3 base, vec3 ray, vec3 pos, float radius, vec3 tint, vec3 dark, vec3 axis, bool rings) {
	float along=dot(ray,pos);
	if(along<=.0)return base;
	float gap=max(.0,1.-along*along);
	float len=sqrt(gap)/radius;
	if(len>(rings?2.36:1.55))return base;
	float entry=along-sqrt(max(0.,radius*radius-gap));
	vec3 source=normalize(rings?vec3(-.69,.67,-.29):vec3(.64,.68,-.54));
	vec3 sky_color=base+tint*.29*exp(-abs(1.-len)*21.);
	if(len<1.002){
		vec3 normal=normalize(ray*entry-pos);
		float light=clamp(dot(normal,source)+.16,0.,1.);
		float lat=dot(normal,axis);
		float mixin=texture(fields,normal.xy*.49+normal.z*.17).g;
		vec2 coord=vec2(dot(normal,axis.yzx)*.12,lat*1.35+.026*mixin);
		vec3 gas=texture(fields,coord).rgb;
		vec2 high=texture(fields,coord*vec2(4.37,7.23)+.09*(gas.gr-.5)).rg;
		float bright=gas.r*.55+gas.g*.23+.12*high.r+.1*high.g;
		vec3 surface=mix(dark,tint,smoothstep(.15,.83,bright));
		if(rings){
			float angle=dot(source,axis);
			float t=-dot(normal,axis)/(abs(angle)<.00001?.00001:angle);
			float distance_to_pole=length(normal+t*source);
			float shade=smoothstep(1.31,1.42,distance_to_pole)*(1.-smoothstep(1.83,1.99,distance_to_pole));
			if(t>0.)light*=1.-.73*shade;
		}
		float rim=pow(1.-clamp(-dot(normal,ray),0.,1.),3.8);
		vec3 planet=surface*(.04+light*1.35)+tint*rim*.36;
		sky_color=mix(sky_color,planet,1.-smoothstep(.998,1.002,len));
	}
	if(rings){
		float p=dot(ray,axis);
		if(abs(p)<.00001)return sky_color;
		float d=dot(pos,axis)/p;
		if(d<.0 || (len<=1. && d>=entry))return sky_color;
		vec3 hit=(ray*d-pos)/radius;
		float r=length(hit);
		if(r<1.21 || r>2.31)return sky_color;
		float shelf=smoothstep(1.224,1.43,r)*(1.-smoothstep(2.07,2.24,r));
		float separation=smoothstep(.013,.029,abs(r-1.773))*smoothstep(.004,.012,abs(r-1.924));
		float sunward=dot(hit,source);
		float shade=smoothstep(.94,1.04,length(hit-min(sunward,.0)*source));
		float lines=.81+.116*sin(r*129.)+.071*cos(r*59.)+.067*sin(281.*r);
		vec3 ice=mix(vec3(.481,.217,.132),vec3(.818,.616,.481),smoothstep(1.79,1.95,r));
		ice+=vec3(.321,.301,.153)*(1.-smoothstep(.013,.065,abs(1.68-r)));
		if(galaxy)ice=mix(ice,vec3(.12)+tint*.53,.63);
		float alpha=clamp(lines*shelf*separation*(.83+.08*sin(r*32.)),.0,.91);
		sky_color=mix(sky_color,ice*lines*(.075+.93*shade),alpha);
	}
	return sky_color;
}

// A separately lit, cloud-covered ocean planet on the Orbit Break run.
// Intersect the sky ray with a real sphere so clouds compress towards the limb.
vec3 ocean_planet(vec3 sky_color, vec3 ray, vec3 sun) {
	vec3 pole=normalize(vec3(-.979,.102,-.123));
	float radius=.428;
	float along=dot(ray,pole);
	float h=1.-along*along;
	float edge=sqrt(max(.0,h))/radius;
	float rim=exp(-19.*abs(edge-1.));
	vec3 scatter=vec3(.118,.397,.972)*.43;
	if(along<=.0)return sky_color;
	if(edge>1.003)return sky_color+rim*scatter;
	vec3 normal=normalize((along-sqrt(max(.0,radius*radius-h)))*ray-pole);
	vec3 day=normalize(sun+.107*vec3(.72,.64,-.79));
	float light=dot(normal,day);
	float terminator=smoothstep(-.217,.46,light);
	vec2 uv=normal.zy*vec2(.694,.916)+normal.x*vec2(.217,.08);
	vec2 coast=texture(fields,uv*.86+vec2(.277,-.148)).rg;
	vec2 rock=texture(fields,uv*2.761+.119*coast.r+.163).rg;
	float land=coast.r*.667+coast.g*.145+rock.g*.082+rock.r*.106;
	vec3 earth=mix(vec3(.016,.039,.159),vec3(.031,.248,.433),smoothstep(.26,.65,land));
	vec3 biome=mix(vec3(.024,.146,.114),vec3(.352,.557,.449),rock.r);
	earth=mix(earth,biome,smoothstep(.57,.593,land)*.54);
	// A sheared low-pressure swirl. A second field supplies the finer
	// cirrus and the shadows of towering clouds on the water below.
	vec2 p=uv-vec2(.176,-.116);
	float storm=2.749*exp(-length(p)*6.23);
	vec2 q=mat2(vec2(cos(storm),sin(storm)),vec2(-sin(storm),cos(storm)))*p;
	q=q*vec2(.614,1.226)+vec2(.669,.532);
	q+=.123*(texture(fields,q*.779).gr-.5);
	vec3 air=texture(fields,q).rgb;
	vec3 haze=texture(fields,q*2.479+.011*(air.gr-.5)).rgb;
	float cloud=.64*air.r+.213*air.g+.147*haze.g;
	float wisps=smoothstep(.38,.696,cloud);
	float wall=smoothstep(.561,.815,cloud+.092*haze.r);
	float shadow=smoothstep(.45,.734,texture(fields,q+vec2(-.008,.014)).r);
	earth*=1.-.49*shadow;
	vec3 ice=mix(vec3(.283,.629,.979),vec3(1.256,1.391,1.593),wall);
	earth=mix(earth,ice,wisps);
	float silver=pow(1.-clamp(-dot(normal,ray),.0,1.),2.46);
	earth*=.017+1.23*terminator*max(.18,light+.231);
	earth+=mix(vec3(.028,.062,.28),vec3(.117,.397,.879),terminator)*silver;
	earth+=vec3(.011,.036,.149)*smoothstep(-.65,.34,light);
	return mix(earth+rim*scatter,sky_color+rim*scatter,smoothstep(.997,1.003,edge));
}

// A low, banded giant to the right of the Relay City wall ride.
// Reconstruct the point on the visible hemisphere. Sampling in its local
// north/east frame keeps the streaks attached to the limb through rolls.
vec3 striped_giant(vec3 sky_color, vec3 ray) {
	vec3 pole=normalize(vec3(.74,-.421,.647));
	float radius=.569;
	float toward=dot(pole,ray);
	if(toward<.81)return sky_color;
	float distance_sq=max(0.,1.-toward*toward);
	float edge=sqrt(distance_sq)/radius;
	float outer=exp(-92.*abs(edge-1.));
	vec3 scatter=vec3(.073,.277,.267)*outer;
	if(edge>1.003)return sky_color+scatter;
	vec3 normal=normalize((toward-sqrt(max(0.,radius*radius-distance_sq)))*ray-pole);
	vec3 north=normalize(vec3(-.263,.937,.135));
	vec3 east=normalize(cross(north,pole));
	float lat=dot(north,normal);
	vec2 uv=vec2(dot(east,normal),lat);
	vec2 cyclone=(uv-vec2(.516,.883))*vec2(.92,1.58);
	float twist=4.83*exp(-16.1*length(cyclone));
	cyclone=mat2(vec2(cos(twist),sin(twist)),vec2(-sin(twist),cos(twist)))*cyclone;
	vec2 wind=cyclone*vec2(.57,3.55);
	vec3 gust=texture(fields,wind*vec2(.714,.277)).rgb;
	wind+=.246*(gust.gr-.5);
	vec3 gas=texture(fields,wind+vec2(.211,.718)).rgb;
	vec3 fine=texture(fields,wind*2.731+.111*gas.gr).rgb;
	float cloud=.53*gas.r+.18*gas.g+.12*gust.r+.17*fine.g;
	float front=lat+.017*(gust.g-.5)+.013*(fine.r-.5);
	float cap=smoothstep(.834,.882,front);
	vec3 haze=mix(vec3(.004,.033,.072),vec3(.028,.55,.473),smoothstep(.234,.704,cloud));
	vec3 amber=mix(vec3(.053,.016,.024),vec3(.596,.175,.057),smoothstep(.22,.741,cloud));
	vec3 color=mix(haze,amber,cap);
	float seam=1.-smoothstep(.009,.036,abs(front-.851));
	color+=vec3(.337,.162,.076)*seam*cloud;
	color=mix(color,mix(vec3(.391,.732,.644),vec3(.861,.663,.394),cap),.51*smoothstep(.595,.792,cloud));
	float sunlit=dot(normal,normalize(vec3(-.875,.419,-.271)));
	float day=smoothstep(-.156,.69,sunlit);
	float rim=pow(1.-clamp(-dot(normal,ray),0.,1.),3.8);
	color*=.044+.701*day;
	color+=vec3(.047,.212,.244)*rim*(.17+.83*day);
	return mix(color,sky_color,smoothstep(.997,1.003,edge))+scatter*(.09+.91*day);
}

// The cloud texture is a spherical light field, not a photograph.
// Red stores optical density, green scattered skylight and blue sunlit edges.
// All three are integrated through the same volume before applying the palette.
vec3 cloud_colour(vec3 background,vec3 ray,vec3 sun,float facing,float lod){
	if(ray.y<.001)return background;
	vec2 origin=normalize(sun.xz);
	vec2 horizon_ray=vec2(dot(origin,ray.xz),dot(vec2(-origin.y,origin.x),ray.xz));
	float u=atan(horizon_ray.y,horizon_ray.x+.000001)*.15915494+.5;
	float v=asin(clamp(ray.y,0.,1.))*.63661977;
	vec3 shape=textureLod(cloud_bank,vec2(u,clamp(v,.001,.999)),lod).rgb;
	float mass=shape.r;
	float air=clamp(shape.g/max(.006,mass),.0,1.);
	float beam=clamp(shape.b/max(.006,mass),.0,1.);
	float above=smoothstep(.031,.379,ray.y);
	float banked=.56*air+.44*beam;
	float light=.53*smoothstep(.14,.82,beam)+.31*smoothstep(.43,.88,banked)+.16*beam;
	float back=pow(facing,6.);
	vec3 bottom=vec3(.18,.31,.674);
	vec3 mid=vec3(.797,1.05,1.29);
	vec3 rim=mix(vec3(2.16,2.38,2.78),vec3(3.21,2.51,1.81),back);
	float density=.86;
	if(sector==1 || sector==3){
		bottom=vec3(.29,.443,.893);
		rim+=vec3(.321,.149,.174);
		mid+=.27;
		density=.91;
	}else if(sector==5 || sector==9 || sector==10){
		bottom=vec3(.174,.239,.455);
		mid=vec3(.716,.884,1.17);
		rim=mix(vec3(1.81,2.06,2.48),vec3(3.17,2.81,2.36),back);
		density=.924;
	}else if(sector==8 || sector==11){
		bottom=vec3(.48,.637,.834);
		mid=vec3(.98,1.14,1.37);
		rim=vec3(2.75,2.58,2.097);
		density=sector==8?.578:.719;
	}else if(sector==0){
		bottom=vec3(.036,.017,.106);
		mid=vec3(.197,.058,.202);
		rim=mix(vec3(.384,.093,.173),vec3(1.57,.304,.114),back);
		density=.769;
	}else if(sector==12){
		bottom=vec3(.071,.047,.153);
		mid=vec3(.552,.196,.163);
		rim=mix(vec3(1.277,.501,.315),vec3(3.671,1.12,.147),back);
		density=.93;
	}else if(sector==13 || sector==6){
		bottom=vec3(.164,.147,.38);
		mid=vec3(.894,.635,.673);
		rim=vec3(2.68,1.66,1.014);
		density=.78;
	}
	vec3 body=mix(bottom,mid,smoothstep(.11,.84,banked+.17*(1.-above)));
	body=mix(body,rim,light);
	body+=rim*(1.-mass)*light*(.48+1.66*back);
	float opacity=mass*density*smoothstep(0.,.062,ray.y);
	return mix(background,body,opacity);
}

vec3 satellite(vec3 sky_color, vec3 ray, vec3 sun) {
	float projection=dot(ray,luna.xyz);
	if(projection<.84)return sky_color;
	float perp=max(0.,1.-projection*projection);
	float rim=sqrt(perp)/luna.w;
	if(rim>1.3)return sky_color;
	vec3 lava=mix(vec3(.067,.719,2.4),vec3(2.99,.362,.048),smoothstep(.75,1.15,fissure));
	vec3 scatter=mix(ion,lava*.31,fissure*.56)*exp(-abs(1.-rim)*31.)*.46;
	if(rim>1.003)return sky_color+scatter;
	vec3 n=normalize(ray*(projection-sqrt(max(.0,luna.w*luna.w-perp)))-luna.xyz);
	vec3 i=normalize(cross(luna.xyz,vec3(0.,1.,0.)));
	vec3 j=cross(i,luna.xyz);
	vec2 uv=vec2(dot(n,i),dot(n,j))+luna.xy*1.72;
	// Impact scars, older dust and a thermally active set of fault lines.
	vec2 cell=texture(fields,uv*.56).rg-.5;
	vec2 rock=uv*.86+cell*.093;
	vec3 bed=texture(dust_map,rock).rgb;
	vec2 slope=texture(rock_map,rock).rg*2.-1.;
	vec3 light_dir=normalize(sun-luna.xyz*.31+i*.25);
	float power=clamp(dot(normalize(n+.62*(i*slope.x+j*slope.y)),light_dir),0.,1.);
	float scatterlight=pow(1.-clamp(-dot(ray,n),0.,1.),3.);
	vec3 vein=texture(fields,uv*.83+.132*cell).rgb;
	float fissures=abs(vein.r+.156*(vein.g-.41)+.31*cell.y-.487);
	vec3 base=mix(vec3(.19,.168,.162),vec3(.69,.764,.893),smoothstep(-.23,.29,cell.x+.14*vein.r));
	vec3 land=base*(bed*2.6+.163)*(.078+power*1.8);
	land+=mist*.136*(1.+power)*scatterlight;
	if(fissure>.02){
		float heat=(1.-smoothstep(.002,.011,fissures))*(.36+vein.b)*1.32
			+.27*exp(-fissures*20.);
		land+=lava*fissure*heat*smoothstep(-.06,.29,cell.y+.14*vein.g);
	}
	return mix(sky_color,land,1.-smoothstep(.998,1.003,rim))+scatter;
}

vec3 distant_planets(vec3 sky_color, vec3 ray, vec3 sun) {
	if(remote==1){
		// Looking back, the garden world is visible just over the main straight.
		vec3 anchor=normalize(vec3(-.979,.102,-.123));
		vec3 target=normalize(vec3(.93,-.386,.024));
		vec3 k=normalize(target-anchor);
		vec3 light=normalize(reflect(sun,k)+vec3(.53,.19,-.1));
		sky_color=ocean_planet(sky_color,reflect(ray,k),light);
	}else if(remote==2){
		sky_color=striped_giant(sky_color,vec3(ray.z,ray.y,-ray.x));
	}else if(remote==3){
		sky_color=world(sky_color,ray,normalize(vec3(.89,.38,-.16)),.168,
			vec3(.23,1.,1.16),vec3(.021,.031,.173),normalize(vec3(-.36,.71,-.77)),true);
	}
	sky_color=world(sky_color,ray,globe.xyz,globe.w,mist*1.49,trough*.51,globe_axis,bands);
	return satellite(sky_color,ray,sun);
}

void sky() {
	vec3 ray=EYEDIR;
	vec3 sun=normalize(sunlight);
	float l=max(0.,dot(ray,sun));
	vec2 coord=ray.xy*.42+ray.z*vec2(.13,.21);
	vec3 clouds=texture(fields,coord).rgb;
	vec3 sky_color=vec3(0.);
	if (sector==2 || sector==4) {
		float belt=pow(max(0.,1.-abs(dot(ray,normalize(vec3(.33,.86,.54)))+.19*(clouds.r-.5))),5.);
		float dust=texture(fields,ray.zy*.53+ray.x*.13).r;
		vec3 nebula=mix(vec3(.053,.21,.53),vec3(.39,.027,.265),smoothstep(.2,.8,dust));
		if(galaxy)nebula=mix(nebula,mix(ion*.54,trough+mist*.125,smoothstep(.16,.88,dust)),.82);
		sky_color=vec3(.003,.005,.028)+nebula*pow(clouds.r*.53+clouds.g*.26+dust*.21,2.4)*(.15+2.25*belt);
		vec2 longitude=SKY_COORDS*vec2(2.,1.);
		sky_color+=vec3(.67,.84,1.)*(stars(longitude*165.)*.66+stars(longitude*440.)*.43);
		if(galaxy){
			sky_color=distant_planets(sky_color,ray,sun);
		}else{
			sky_color=world(sky_color,ray,normalize(sector==2?vec3(.308,.298,-.898):vec3(.77,.37,-.59)),sector==2?.153:.46,vec3(1.6,.658,.245),vec3(.27,.044,.024),normalize(vec3(-.25,1.,.04)),sector==2);
			if(sector==4)sky_color=ocean_planet(sky_color,ray,sun);
			else sky_color=world(sky_color,ray,normalize(vec3(-.91,.16,.4)),.26,vec3(.19,1.,.83),vec3(.009,.058,.17),normalize(vec3(.2,.95,.1)),false);
			if(sector==2)sky_color=striped_giant(sky_color,ray);
			sky_color=world(sky_color,ray,normalize(vec3(-.2,-.54,-.84)),.175,vec3(.67,.72,.89),vec3(.14,.125,.17),normalize(vec3(.6,.64,.24)),false);
		}
	} else if (sector==1 || sector==3) {
		float alt=smoothstep(-.05,.8,ray.y);
		sky_color=mix(horizon*1.52,zenith,sqrt(alt));
		vec2 plane=ray.xz/(abs(ray.y)+.062)*.067;
		vec3 sheet=texture(fields,plane+vec2(.17)).rgb;
		float density=.75*sheet.r+.25*sheet.g;
		float vapor=smoothstep(.245,.73,density-.23*ray.y);
		vec3 cirrus=mix(vec3(.42,.56,.81),vec3(1.53,1.51,1.46),density);
		sky_color=mix(sky_color,cirrus,vapor*.146);
		if (ray.y<0.) {
			sky_color=mix(sky_color,mix(vec3(.22,.352,.55),cirrus,smoothstep(.25,.65,density)),smoothstep(0.,.26,-ray.y));
		}
	} else if(sector==7 || sector==12) {
		float facing=pow(.5+.5*dot(ray,sun),2.);
		float h=max(ray.y,0.);
		vec3 low=sector==7 ? vec3(.448,.632,.894) : mix(vec3(.267,.236,.34),vec3(1.58,.714,.22),facing);
		vec3 high=sector==7 ? vec3(.019,.12,.43) : vec3(.041,.045,.112);
		vec3 rim=sector==7 ? vec3(1.28,1.44,1.72) : vec3(1.24,.77,.41);
		sky_color=mix(low,high,1.-exp(-h*4.4));
		vec2 chart=ray.xz/(h+.08)*vec2(.073,.092);
		vec3 base=texture(fields,chart).rgb;
		vec3 shape=texture(fields,chart*2.7+.05*base.r).rgb;
		float mass=dot(base,vec3(.62,.10,.03))+dot(shape,vec3(.18,.07,.0));
		float opacity=smoothstep(.392,.665,mass-.17*h)*smoothstep(.0,.082,h);
		float light=smoothstep(.34,.69,mass+.08*shape.g-.14*base.g);
		vec3 cloud=mix(low*.59,rim*1.56,light);
		if(sector==12){
			// A low western sun, banks of copper cloud and cool shadow detail.
			vec2 weather=ray.xz/(h+.125)*vec2(.14,.332);
			// High in the sky the approaching bank covers a wide angle.
			// Keep its soft falloff and avoid folding its silhouette back
			// on itself as the camera looks straight up the lift.
			float overhead=smoothstep(.22,.84,h);
			float shear=mix(1.,.026,overhead);
			vec3 drift=texture(fields,weather+.091*mix(vec2(.5),base.rg,shear)).rgb;
			vec3 vapour=texture(fields,weather*2.7+.13*mix(vec2(.5),drift.rg,shear)).rgb;
			float sheet=mass*.455+.252*drift.r+.164*drift.b+.126*mix(vapour.r,.5,overhead);
			float lower=smoothstep(.312,.641,sheet);
			float scallop=smoothstep(.326,.54,sheet)*(1.-smoothstep(.502,.624,sheet));
			opacity=smoothstep(.218,.417,sheet)*smoothstep(.0,.118,h)*(1.-.86*overhead);
			vec3 shadow=mix(vec3(.041,.032,.096),vec3(.123,.067,.079),facing);
			vec3 edge=mix(vec3(.524,.252,.183),vec3(2.49,.97,.29),facing);
			cloud=mix(shadow,edge,scallop*(.132+.592*lower));
			vec3 dusk=mix(vec3(.126,.072,.162),vec3(.941,.269,.085),facing);
			sky_color=mix(dusk,high,smoothstep(.013,.721,h));
			sky_color+=vec3(.91,.427,.06)*pow(l,6.)*(1.-smoothstep(.098,.33,h));
		}
		sky_color=mix(sky_color,cloud,opacity*(sector==12?.49:.163));
		sky_color=mix(sky_color,zenith,smoothstep(.0,.22,-ray.y));
	} else if (sector==0) {
		float facing=pow(.5+.5*dot(ray,sun),2.);
		float h=max(ray.y,0.);
		vec3 low=mix(vec3(.28,.023,.09),vec3(1.74,.241,.15),facing);
		vec3 high=mix(vec3(.059,.046,.16),vec3(.003,.005,.039),smoothstep(.07,.44,h));
		sky_color=mix(low,high,1.-exp(-h*11.2));
		vec2 plane_uv=ray.xz/(h+.073)*vec2(.037,.068);
		vec2 storm=texture(fields,plane_uv).rg;
		float haze=smoothstep(.285,.7,storm.r*.72+storm.g*.28);
		vec3 cloud=mix(low*.62,high*.72,smoothstep(.13,.75,storm.r+max(0.,h-.038)));
		sky_color=mix(sky_color,cloud,haze*smoothstep(.0,.08,h)*.26);
		sky_color+=stars(SKY_COORDS*vec2(620.,310.))*.58*smoothstep(.09,.47,h);
		sky_color=mix(sky_color,vec3(.061,.036,.071),smoothstep(.0,.11,-ray.y));
	}
	if(sector!=0 && sector!=1 && sector!=2 && sector!=3 && sector!=4 && sector!=7 && sector!=12){
		float h = clamp(ray.y,0.,1.);
		float facing = pow(max(.0,dot(ray,sun)),3.);
		sky_color = mix(horizon,zenith,1.-exp(-h*4.68));
		sky_color += glow*facing*exp(-h*4.)*.61;
		vec2 uv = ray.xz/(h+.089)*vec2(.064,.091);
		vec3 coarse = texture(fields,uv*.74).rgb;
		vec3 fine = texture(fields,uv*2.7+.02*coarse.r).rgb;
		float density = dot(coarse,vec3(.60,.17,.0))+dot(fine,vec3(.15,.08,.0));
		float opacity = smoothstep(clouds_cover-.22,clouds_cover+.23,density);
		float edge = smoothstep(.19,.62,coarse.g*.58+fine.r*.42);
		float backlit = pow(l,4.7);
		vec3 cloud = mix(zenith*.59+horizon*.15,horizon*.91+glow*.21,edge);
		cloud += glow*backlit*pow(1.-opacity,2.4)*3.1;
		sky_color = mix(sky_color,cloud,opacity*.155*smoothstep(-.026,.117,h));
		if(sector==13){
			float band=sin(5.*ray.x+coarse.g*.76+.15);
			float aurora=exp(-abs(ray.y-.52-.11*band)*8.)*(coarse.r*.48+.4);
			sky_color+=vec3(.02,.35,.32)*aurora;
		}
		sky_color=mix(sky_color,zenith*.32,smoothstep(.04,.40,-ray.y));
	}
	if(sector!=2 && sector!=4)sky_color=cloud_colour(sky_color,ray,sun,l,AT_CUBEMAP_PASS?3.:0.);
	vec3 sunlight_color=sector==12 ? vec3(1.,.51,.18) : glow;
	sky_color+=sunlight_color*(pow(l,52.)*.32+pow(l,470.)*.94+smoothstep(.99965,.99979,l)*6.7);
	COLOR=sky_color;
}
