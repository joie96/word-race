	// The large strata and small stone grains share a continuous fold.
	// Keep the real position for shadows, shoreline and landmark placement.
	vec4 survey=survey_at(p.xz);
	vec4 weather=survey-.5;
	vec3 mineral_p=stone_space(fields,p);
	// Long waves fold the large strata. Keep the high-frequency PBR
	// projection out of the warp to avoid smearing near-vertical detail.
	vec3 strata_p=mineral_p+vec3(6.31*weather.b,2.77*weather.b+1.86*weather.g,-3.56*weather.b);

	vec3 tex=strata_p*vec3(.036,.054,.036);
	vec4 fx,fy,fz;
	fissures(strata,tex,weights,fx,fy,fz);
	vec4 facets=fx*weights.x+fy*weights.y+fz*weights.z;
	vec4 macro=triplanar(fields,mineral_p*.0042,weights);
	macro.rgb=clamp(macro.rgb+vec3(.194*weather.b-.119*weather.r,.163*weather.g+.135*weather.a,.24*weather.b),vec3(.06),vec3(.95));
	// Clay, moraine and scree gather in hollows distinct from the bed.
	vec2 fan=vec2(mineral_p.x+.36*mineral_p.z-.48*mineral_p.y,
				   mineral_p.z-.29*mineral_p.x+.73*mineral_p.y);
	vec2 silt=textureLod(fields,fan*.0118,5.1).rg-vec2(.4,.49);
	vec2 wash=textureLod(fields,fan.yx*.0391+vec2(.19,.62),5.2).rg-vec2(.4,.49);
	vec3 grit_p=mineral_p+vec3(silt.x*2.83+wash.y*.97,silt.y*1.47+wash.x*.77,wash.x*1.72-silt.y*1.43);
	float basin=smoothstep(-.186,.21,silt.x+.57*(macro.r-.4)+.43*silt.y+.24*wash.x);
	// On the exposed canyon floor, lava flats and dunes even the fine
	// sediment can cover the entire screen. Reorient both colour and
	// relief per patch instead of laying a six-metre grid over a jump.
	vec4 dust;
	if(GEOLOGY==0 || GEOLOGY==8 || GEOLOGY==11 || GEOLOGY==10){
		vec4 grit_x,grit_y,grit_z;
		fissures(sediment,grit_p*vec3(.152,.163,.152),weights,grit_x,grit_y,grit_z);
		dust=grit_x*weights.x+grit_y*weights.y+grit_z*weights.z;
		dust.b=.47+1.195*(dust.b-.47);
	}else{
		vec2 grains=grit_p.xz*.157;
		vec2 spill=mat2(vec2(.504,.8637),vec2(-.8637,.504))*grit_p.xz*.0973;
		float beach=clamp(.42+.47*wash.x+.19*basin+.62*weather.a,.04,.96);
		vec4 floor_grit=mix(texture(sediment,grains),texture(sediment,spill),beach);
		floor_grit+=(floor_grit-vec4(.5,.5,.47,.53))*.37;
		dust=texture(sediment,grit_p.zy*.157)*weights.x+floor_grit*weights.y+
				texture(sediment,grit_p.xy*.157)*weights.z;
	}
	float noise=macro.r*.53+macro.g*.25+facets.a*.22;
	float shelf=smoothstep(.39,.91,n.y+.43*(noise-.51));
#ifdef DRY_GROUND
	float fen=.0;
	float bank=.0;
	if(terrain && lake_centre.w>.0){
		vec2 local=p.xz-lake_centre.xz;
		float radius=length(vec2(dot(local,vec2(-lake_chart.y,lake_chart.x)),dot(local,lake_chart.xy))*lake_chart.zw);
		float fringe=1.-smoothstep(lake_centre.w-.205,lake_centre.w+.204,radius+.17*weather.b);
		float mark=p.y-lake_centre.y;
		// Damp sand and pockets of reeds follow height and slope, rather
		// than a circular decal that might continue onto the next slope.
		bank=fringe*(1.-smoothstep(.72,4.82,mark+1.64*wash.x+1.14*weather.g));
		fen=fringe*smoothstep(.23,2.4,mark)*(1.-smoothstep(4.44,11.31,mark-5.3*weather.r))*
			smoothstep(.297,.783,.51+.74*weather.r-.41*weather.g+.71*weather.b+.61*(dust.b-.5)+.57*wash.x+.27*(facets.b-.5));
	}
#endif
	float layers=sin(strata_p.y*.486+macro.r*8.6+facets.a*1.3+2.67*silt.y);
	float stream=smoothstep(.55,.944,survey.r+.186*(facets.b-.5)+.28*wash.x);
	float spall=smoothstep(.26,.86,survey.a+.147*(facets.a-.5)+.31*silt.x);
	float sunrock=smoothstep(.12,.89,survey.b+.312*(facets.b-.5)+.156*wash.y);
	float snow=smoothstep(.21,.88,n.y+(noise-.48)*.74+smoothstep(snow_line,snow_line+93.,p.y)*.37);
	vec3 stonebase=stone*(.47+facets.b*.71+macro.g*.27+layers*.064);
	vec3 sand=earth*(.414+.44*noise+.65*dust.b+.242*(basin-.5));
	base=mix(stonebase,sand,shelf);
	if(terrain){
		base*=.75+.39*macro.r;
		base*=mix(vec3(.82,.846,.854),vec3(1.138,1.10,1.077),sunrock)*(1.-.178*stream);
		if(glass)base=mix(base,vec3(.74,.82,.94),snow);
	}else {
		base*=change;
		if(i==15)base=mix(base,sand,.32);
	}
	if(jungle||japan){
		float canopy=smoothstep(.42,.82,noise+.27*n.y);
#ifdef DRY_GROUND
		if(toured_surface)canopy*=clamp(.81+.55*site.r-.29*site.b-(lava?.92:.45)*site.g,0.,1.);
#endif
		base=mix(base,moss*(.47+dust.b*.86),canopy);
	}
	vec2 bump=facets.xy-.5+(dust.xy-.5)*.49;
	smoothness=.64+.29*facets.a;
	ao=.63+.37*smoothstep(.02,.43,facets.b);
	vec3 bed_normal = vec3(.0);
	if(GEOLOGY==0 || jungle || japan){
		// Project the height gradient onto each wall. A slope along
		// image X runs along world Z on an east or west facing wall.
		vec3 ph = mineral_p*vec3(.023,.026,.023);
		ph.y += .083*(macro.b-.5)+.043*(macro.r-.5)+.054*ph.x-.024*ph.z;
		ph.xz += .078*(macro.rg-.5);
		if(GEOLOGY==0){
			// Tilt the shelves as a unit. Large displacements driven by fine
			// noise fold the layers back over themselves at canyon scale.
			ph=mineral_p*vec3(.0174,.0213,.0174);
			ph.y+=.063*ph.x+.129*ph.z+.005*(macro.r-.5);
		}
		if(jungle){
			// Larger, more continuous beds in the rainforest cliffs.
			ph=mineral_p*vec3(.0148,.0187,.0148);
			ph.y+=.074*ph.x-.096*ph.z+.014*(macro.r-.5);
			ph.xz+=.012*(macro.gb-.5);
		}
		if(GEOLOGY==5){
			// Gently tilted limestone strata run continuously through a bore.
			ph=mineral_p*vec3(.0127,.0163,.0127);
			ph.y+=.117*ph.x-.172*ph.z+.006*(macro.r-.5);
			ph.xz+=.004*(macro.gb-.5);
		}
		ph.y+=.087*weather.b+.032*weather.g;
		vec4 face_x,face_y,face_z;
		fissures(bedding,ph,weights,face_x,face_y,face_z);
		vec4 slab=face_x*weights.x+face_y*weights.y+face_z*weights.z;
		face_x.xy-=.5;
		face_y.xy-=.5;
		face_z.xy-=.5;
		bed_normal=vec3(.0,face_x.y,face_x.x)*weights.x+
			vec3(face_y.x,.0,face_y.y)*weights.y+vec3(face_z.xy,.0)*weights.z;
		bed_normal-=n*dot(n,bed_normal);
		float mask = (GEOLOGY==0 || GEOLOGY==5?1.:.77)*(1.-shelf*.874);
		bed_normal*=mask*1.72;
		float exposure = smoothstep(.16,.961,slab.a);
		float patina=clamp(slab.b*.66+facets.b*.28+macro.b*.32-.14,.0,1.);
		if(GEOLOGY==0){
			bed_normal*=.792;
			vec3 quartz=mix(vec3(.065,.037,.031),vec3(.397,.249,.161),patina);
			vec3 wallmix=mix(quartz*.83,vec3(.223,.201,.198),.42*macro.r);
			// A weathered pale cap and iron-rich shelves over darker rock.
			float seam=sin(.137*mineral_p.y+.029*mineral_p.z-.013*mineral_p.x+2.7*macro.r+.83*silt.x);
			float cap=smoothstep(.35,1.14,seam+.71*silt.x+.372*(slab.b-.52));
			wallmix*=mix(vec3(.80,.741,.767),vec3(1.27,1.18,1.054),sunrock);
			// Talus aprons below a pale seam, with dark runoff in cracks.
			wallmix*=1.-stream*(.157+.167*spall);
			wallmix*=mix(vec3(.864,.78,.742),vec3(1.34,1.29,1.14),cap*.74+.36*basin);
			base*=mix(vec3(.86,.74,.68),vec3(1.14,1.25,1.18),basin);
			base=mix(base,wallmix*(.77+.184*change+.18*macro.g),mask);
			smoothness=.732+.139*dust.b;
		}
		if(jungle){
			vec3 outcrop=normalize(n+bed_normal*1.28);
			float face=smoothstep(.04,.77,outcrop.y+.21*(macro.g-.5));
			float host=smoothstep(.236,.91,patina+.14*facets.a);
			float lichen=smoothstep(.339,.734,noise*.63+face*.426+.137*slab.a+.24*(basin-.5)+.22*weather.r-.173*weather.g+.186*weather.b);
			vec3 chalk=mix(vec3(.047,.036,.023),vec3(.417,.347,.236),host);
			vec3 green=mix(vec3(.017,.036,.009),vec3(.138,.251,.023),dust.g);
			vec3 surface=mix(chalk,green,lichen);
			surface*=.51+.27*slab.a+.24*facets.b+.126*(basin-.5);
			base=mix(base,surface,motion==34?.964:.63);
			if(motion==34){
				float sky=smoothstep(.017,.825,UV2.x);
				float close=smoothstep(.028,.866,UV2.y);
				base*=mix(vec3(.209,.291,.193),vec3(1.,.992,.973),sky)*(.62+.38*close);
				ao*=mix(.291,1.,sky)*(.38+.62*close);
				light+=vec3(.047,.042,.016)*host*exposure*(1.-sky);
			}
			mask*=1.-.44*lichen;
			smoothness=.623+.177*facets.a+.19*lichen;
		}
		if(GEOLOGY==5){
			vec3 outcrop=normalize(n+bed_normal*1.41);
			float face=smoothstep(.04,.67,outcrop.y+.21*(macro.g-.5));
			float host=smoothstep(.21,.86,patina+.19*facets.a);
			float lichen=smoothstep(.44,.731,noise*.67+face*.34+.134*slab.a+.196*weather.r+.168*weather.b-.257*weather.g);
			float roof=1.-smoothstep(-.46,.0,n.y);
			vec3 chalk=mix(vec3(.051,.067,.079),vec3(.598,.614,.598),host);
			vec3 green=mix(vec3(.046,.119,.047),vec3(.307,.411,.144),dust.g);
			base=mix(chalk,green,lichen);
			base*=.49+.26*slab.a+.28*facets.b;
			base=mix(base,base*.731,.28*macro.g+.54*macro.b);
			if(motion==34){
				float sky=smoothstep(.024,.781,UV2.x);
				float near_ao=smoothstep(.011,.827,UV2.y);
				base*=mix(vec3(.184,.223,.348),vec3(1.,.992,.973),sky)*(.59+.41*near_ao);
				ao*=mix(.24,1.,sky)*(.31+.69*near_ao);
				coat*=.24+.76*sky;
			}
			mask*=1.-.39*lichen;
			bed_normal*=1.26;
			smoothness=.641+.177*facets.a-.151*roof;
			// Reflected blue from cool galleries and orange under the last vault.
			float vent=1.-smoothstep(41.,123.,length(vec3(p.x+100.,p.y*.96,p.z+316.)));
#ifdef DRY_GROUND
			if(toured_surface)vent=site.g*(.52+.58*(1.-site.a));
#endif
			float fire=vent*vent*(.486+.418*roof+.15*cos(3.1*wind+p.x*.18+p.z*.041));
			light+=vec3(.636,.138,.011)*fire*(.21+.53*slab.b)*exposure;
			light+=vec3(.012,.036,.087)*(.13+.64*roof)*host*exposure;
		}
		base*=mix(1.,(.351+.84*patina+.13*dust.b)*(.421+.721*exposure),mask);
		bump*=1.-.54*mask;
		ao*=1.-.54*mask*(1.-exposure);
	}
	if(GEOLOGY==8 || GEOLOGY==11){
		// Wind ripples lie across the lee of each dune. Suppress the
		// sub-pixel wave before it starts to shimmer in the distance.
		// Sand gathers in tongues behind the exposed ridges. Fold the
		// crests around the banks and leave patches of clean wind-scour.
		vec2 drift=vec2(.799,.602);
		vec2 along=vec2(-.602,.799);
		vec2 duct=vec2(dot(mineral_p.xz,drift),dot(mineral_p.xz,along));
		vec2 windward=textureLod(fields,duct*vec2(.0162,.0071)+vec2(.18,.49),4.8).rg;
		float terrace=windward.r+.51*windward.g+.43*(macro.r-.41)+.29*weather.g;
		float scoured=smoothstep(.35,.91,terrace+.19*(facets.b-.5));
		float dune=duct.x+1.81*silt.x+4.92*(macro.r-.4)+6.24*(windward.r-.4)+.153*p.y;
		// Crescent ripples split, change wavelength and stop in the
		// wake of a dune. Avoid a sine wave marching across its face.
		float eddy=1.84*sin(.257*duct.y+9.1*weather.b+4.4*windward.g)+.536*sin(.806*duct.y+4.3*wash.x+1.7*windward.g);
		float ridge=dune*4.382+1.16*facets.a+1.86*macro.g+4.361*weather.b+eddy;
		float spare=dune*3.13-2.614*silt.y+macro.b*3.1+duct.y*.56-.741*eddy;
		float strands=smoothstep(.316,.642,survey.a+.59*silt.y-.44*wash.x+.43*(dust.b-.47));
		float fade=1.-smoothstep(.74,3.14,fwidth(ridge));
		float ripples=mix(sin(ridge)*fade,sin(spare)*(1.-smoothstep(.72,3.14,fwidth(spare))),sunrock);
		ripples*=mix(.05,1.,scoured*strands)*(1.-.61*stream);
		float slant=sin(dune*.562+4.17*windward.g+.81*macro.b+3.1*weather.b)*scoured;
		float clay=smoothstep(.21,.89,facets.b*.62+dust.b*.26+slant*.13+.173*windward.r);
		vec3 slip=mix(vec3(.394,.183,.062),earth,.411+.492*clay+.088*scoured);
		if(GEOLOGY==11 && terrain){
			float crescent=sin(.182*dune+1.31*macro.g+4.38*windward.r+2.32*weather.g+3.54*weather.b);
			float edge=pow(.5+.5*crescent,3.)*smoothstep(.34,.95,n.y);
			slip=mix(vec3(.542,.266,.096),vec3(.996,.693,.313),.51*clay+.17*macro.b+.17*edge+.137*scoured);
			shelf=smoothstep(.15,.83,n.y+.146*(noise-.51));
			bump+=drift*edge*.21;
		}
		float pale=smoothstep(.18,.87,survey.g-.35*weather.b+.29*wash.x-.21*(facets.b-.5));
		slip*=mix(vec3(.78,.596,.471),vec3(1.18,1.24,1.34),pale);
		// Broken bands of darker washed gravel and pale quartz separate
		// the lee slope from the orange, sunlit sand along each crest.
		float gravel=smoothstep(.498,.821,.435+.27*spall+.34*weather.r-.23*weather.g+.116*slant+.296*(facets.b-.5)+.46*wash.x);
		float quartz=smoothstep(.37,.866,.24+.42*sunrock-.27*weather.a+.274*weather.g+.181*(dust.b-.5)+.176*slant);
		slip*=mix(vec3(1.),vec3(.69,.561,.511),gravel);
		slip=mix(slip,vec3(.939,.724,.421)*(.69+.72*facets.b),.61*quartz*(1.-gravel));
		vec3 claypan=vec3(.356,.156,.051)*(.97+.33*sunrock+.56*facets.b);
		slip=mix(slip,claypan,stream*(.26+.41*spall));
		base*=mix(vec3(.787,.698,.627),vec3(1.23,1.167,1.095),basin);
		base=mix(base,slip*(.812+.36*dust.b+.127*ripples+.106*(scoured-.5)+.095*(basin-.5)),shelf*.88);
#ifdef DRY_GROUND
		if(toured_surface){
			// Green, damp sand near palm roots. Sun-baked ochre on the
			// opposing slopes, with pale limestone chips about the ruins.
			float tide=smoothstep(.22,.91,site.r+.24*(macro.b-.5)+.19*(dust.b-.5))*shelf;
			float chips=smoothstep(.35,.91,site.g+.15*site.b+.37*(facets.a-.5))*shelf;
			vec3 mulch=mix(vec3(.115,.073,.028),vec3(.209,.279,.066),clay);
			base*=mix(vec3(.78,.68,.59),vec3(1.24,1.27,1.14),site.a);
			base=mix(base,vec3(.64,.419,.171)*(.72+.5*facets.b),chips*.61);
			base=mix(base,mulch*(.66+.74*dust.b),tide*.92);
			smoothness=mix(smoothness,.32+.14*noise,tide);
		}
#endif
		#ifdef DRY_GROUND
		if(terrain && lake_centre.w>.0){
			vec3 wet_slip=vec3(.351,.191,.076)*(.618+.49*dust.b+.314*facets.b+.09*ripples);
			vec3 grasses=mix(vec3(.081,.105,.019),vec3(.247,.262,.064),clay)*(.726+.57*dust.b+.22*wash.x);
			base=mix(base,wet_slip,bank*.92);
			base=mix(base,grasses,fen*.844);
			smoothness=mix(smoothness,.247+.119*noise,bank);
			ao*=1.-fen*.22;
		}
#endif
		bump=mix(bump,(dust.rg-.5)*.49+drift*(.106*ripples+.047*slant),shelf*.72);
	}
#ifdef DRY_GROUND
	if(toured_surface && GEOLOGY==0){
		float quarry=smoothstep(.12,.79,site.g+.28*(macro.g-.5));
		base*=mix(vec3(1.06,1.02,.939),vec3(.59,.716,.868),quarry);
		base*=1.+.47*(site.a-.5)-.127*site.b;
	}
#endif
	metal=.015;
	coat=.0;
	if(glass && (terrain || i==14 || i==17 || motion==63)){
		// Thin snow lodges on ledges, but the upwind faces are scoured.
		// Carry the same tilted beds through the terrain and opposing spurs.
		vec3 ph=mineral_p*vec3(.017,.015,.017);
		ph.y+=.44*ph.z-.23*ph.x+.084*(macro.r-.5);
		ph.xz+=.033*(macro.gb-.5);
		ph.y+=.138*weather.b+.047*weather.g;
		vec4 cx,cy,cz;
		fissures(bedding,ph,weights,cx,cy,cz);
		vec4 plates=cx*weights.x+cy*weights.y+cz*weights.z;
		cx.xy-=.5;
		cy.xy-=.5;
		cz.xy-=.5;
		vec3 ridges=vec3(0.,cx.y,cx.x)*weights.x+vec3(cy.x,.0,cy.y)*weights.y+vec3(cz.xy,.0)*weights.z;
		ridges-=n*dot(n,ridges);
		vec3 streaks=vec3(mineral_p.x+.21*mineral_p.y,mineral_p.y*.41,mineral_p.z-.17*mineral_p.y)*.0193;
		vec4 seams=triplanar(fracture,streaks+vec3(.16,.27,.11)+.052*(macro.rgb-.5),weights);
		float crack=smoothstep(.31,.77,seams.b);
		float crust=smoothstep(.264,.932,plates.a);
		float sky=smoothstep(snow_line-31.,snow_line+62.,p.y);
		float gully=1.-smoothstep(.31,.71,plates.b+.27*(facets.b-.5));
		float lee=dot(n,vec3(.09,.0,-.116))+.117*sky;
		float chip=clamp(plates.b*.79+facets.b*.32+macro.r*.26-.16,.0,1.);
		float grain=.31*(dust.g-.47)+.233*(seams.a-.46)+.346*(facets.b-.51);
		float shoulder=n.y+lee+.406*(basin-.5)-.415*weather.g+.23*weather.b-.282*spall+.178+.182*stream+1.24*(noise-.51)+.38*(chip-.45)+.53*ridges.y+grain;
#ifdef DRY_GROUND
		if(toured_surface)shoulder+=.55*(site.a-.5)-.29*site.g-.23*site.b+.17*site.r;
#endif
		float snowpack=smoothstep(.472,.772,shoulder);
		float dusting=smoothstep(.287,.671,shoulder+.15*(gully-.37))*.41;
		float coat_snow=clamp(dusting+snowpack*(1.-dusting),.0,1.);
		float fissure=crack*(.71+.29*gully);
		vec3 rock=mix(vec3(.012,.017,.041),vec3(.171,.196,.243),chip)*(.515+.76*macro.r+.134*layers);
		rock*=mix(.45,1.04,crust)*(1.-.33*fissure);
		vec3 firn=mix(vec3(.528,.688,.857),vec3(.828,.915,.989),smoothstep(.3,.77,noise+.19*sky-.051*gully));
		firn*=.85+.22*dust.b+.086*seams.a+.087*(basin-.5);
		rock*=mix(vec3(.78,.771,.814),vec3(1.23,1.174,1.111),basin);
		// Snow gathers in the sheltered crease while thin compressed ice
		// leaves a blue seam through the exposed splinters.
		float seam=smoothstep(.49,.902,stream*.67+spall*.45+.22*(seams.a-.46));
		rock*=mix(vec3(.78,.848,.966),vec3(1.23,1.17,1.04),sunrock);
		rock=mix(rock,vec3(.041,.176,.28)*(.67+.71*chip),seam*.69);
		firn*=mix(vec3(.79,.889,.99),vec3(1.101,1.085,1.024),sunrock);
		#ifdef DRY_GROUND
		float frosted=clamp(bank+.396*fen,.0,1.);
		firn=mix(firn,vec3(.149,.461,.56)*(.568+.63*plates.b+.42*crack),frosted*.786);
		rock*=mix(vec3(1.),vec3(.426,.752,.897),frosted*.82);
#endif
		base=mix(rock,firn,coat_snow);
		light=vec3(.051,.092,.183)*sky*coat_snow*.64;
		bed_normal=ridges*(1.73-1.42*coat_snow);
		bump=(bump+.21*(seams.rg-.5))*(.81-.59*coat_snow);
		smoothness=mix(.43+.28*plates.a,.687+.19*facets.a,coat_snow);
		ao*=mix(.69+.31*crust,.979,coat_snow);
	}
#ifndef DRY_GROUND
	if(i==16 || i==36){
		// Glacial blue travels through the ice below a band of porous
		// compacted snow. Air in the fissures scatters light at the rim.
		vec3 warped=mineral_p*vec3(.0087,.0049,.0087)+.031*(facets.abg-.5)+.113*(macro.rgb-.5);
		vec4 plates=triplanar(fracture,warped,weights);
		vec4 fissure=triplanar(fracture,warped*3.1+vec3(.35,.1,.76),weights);
		float splits=smoothstep(.29,.83,plates.b)*(.68+.32*facets.a);
		float vein=smoothstep(.36,.79,fissure.b);
		float porous=smoothstep(.04,1.08,local_p.y+.31*(macro.g-.5));
		float frost=smoothstep(.51,.89,n.y+.16*porous+.52*(noise-.52));
		if(i==36)frost=1.;
		vec3 eye=normalize(CAMERA_POSITION_WORLD-p);
		float rim=1.-clamp(abs(dot(n,eye)),0.,1.);
		float sky=clamp(.092+.58*porous+.82*(noise-.39)+.148*rim,0.,1.);
		vec3 blue=mix(vec3(.012,.065,.201),vec3(.176,.617,.938),sky*sky);
		blue=mix(blue,vec3(.54,.858,1.),(vein*.14+splits*.32)*(.35+macro.b)+.123*rim);
		blue*=.73+.53*facets.a+.19*(dust.b-.44);
		base=mix(blue,vec3(.82,.93,.97)*(.71+.53*noise),frost);
		bump=(plates.xy-.5)*.49+(fissure.xy-.5)*.37+(dust.xy-.5)*.183;
		smoothness=.216+.25*plates.a+.27*frost;
		ao=.73+.24*porous;
		light=blue*(.073+.067*sky+.184*rim+.083*vein+.128*splits)*(1.-frost*.84);
		coat=.481-.305*frost;
	}
#endif
	if(terrain || (patch_span>1. && (motion==0 || motion==8))){
		float ambient=sky_exposure(p.xz);
		// Share the contact shadow with the first metres of nearby rocks.
		// Interpolate the actual two triangles, also in split-screen.
		if(!terrain) {
			float floor_y=ground_at(p.xz);
			float rim=smoothstep(.02,motion==8?5.4:10.1,p.y-floor_y);
			ambient=mix(ambient,1.,rim);
			light*=ambient;
		}
		ao*=ambient;
		base*=.18+.82*ambient;
	}
	if(lava){
		// The nearest mineral joint is defined in metres, not in the UV
		// projection of a particular triangle. It follows sharp corners,
		// including the transition from a cliff to the ground below.
		vec3 bed=mineral_p*vec3(.039,.035,.039);
		vec2 chart=vec2(mineral_p.x+.397*mineral_p.z,mineral_p.y+.789*mineral_p.z)*.061;
		vec3 curl=textureLod(fields,chart*.319,2.1).rgb-.5;
		// The large blocks move with the strata. A slow shear bends the
		// joints while preserving the sharp, narrow fracture lips.
		vec3 shear=vec3(silt.y+.61*wash.x,macro.x-.4,silt.x+.57*macro.y-.28);
		vec3 cell=bed+.057*shear+.0252*curl+.0023*(texture(fields,chart*.81).rgb-.5);
		float joint=textureLod(joints,cell,0.).r;
		float twig=textureLod(joints,cell.yxz*1.931+vec3(.561,.114,.277),0.).r;
		float pixel=min(1.,length(fwidth(bed))*5.94);
		float minimum=4.1/float(textureSize(joints,0).x);
		float width=clamp(.047+minimum+pixel*.46+.033*curl.b,.054,.49);
		float seam=(1.-smoothstep(minimum,width,joint))*.063/width;
		float ash=sqrt(texture(embers,chart*.423+.106*curl.rg).r);
		float core=seam*(.36+.62*smoothstep(-.161,.207,curl.x))*(.924+.64*ash);
		float branch=(1.-smoothstep(minimum,width*.913,twig))*(1.-smoothstep(.094,.594,joint));
		// Coarse cold crust interrupts whole clusters of fissures.
		// A second, oblique projection keeps molten pockets irregular
		// where one vent extends over several rock columns.
		vec2 chill=textureLod(fields,vec2(mineral_p.y+.47*mineral_p.x-.16*mineral_p.z,
				mineral_p.z-.26*mineral_p.y+.72*mineral_p.x)*.00383+vec2(.17,.53),4.3).rg-vec2(.40,.49);
		float layer=chill.x+.56*chill.y+.42*silt.x+.35*wash.x+.27*curl.y+.18*(facets.b-.5);
		float open=smoothstep(-.105,.195,layer);
		float chimney=smoothstep(.086,.311,layer+.37*ash);
		float heat=core*(.013+1.08*open)+branch*(.04+.83*ash)*(.84-curl.b)*chimney;
		heat=mix(heat,.001+.024*open,smoothstep(.33,.92,pixel));
		float caldera=1.-smoothstep(27.,62.,length(vec2(p.x-444.,(p.z+175.)*.37)));
		float vent=1.-smoothstep(27.,78.,length(vec2(p.x+4.,p.z-467.)));
#ifdef DRY_GROUND
		if(toured_surface){
			// Each new foundry burns into the terrain at its own height.
			// Keep the glowing core close to the source, with a broader
			// belt of cool clinker where the molten rock has solidified.
			caldera=smoothstep(.105,.88,site.g+.13*(macro.b-.5)+.18*(site.a-.5));
			vent=.41*site.b*(1.-site.r)*smoothstep(.15,.55,site.g);
		}
#endif
		float fire=max(1.-smoothstep(-52.,-22.,p.y),max(caldera,vent));
		// Lichen retreats from the hot fault instead of carrying the
		// green hillside through molten rock. Keep cool grass on high peaks.
		float hot_edge=(1.-smoothstep(.036,.278,joint))*(.41+.84*ash)*(.11+open);
		vec3 charred=mix(vec3(.019,.011,.021),vec3(.113,.071,.061),smoothstep(.19,.81,noise*.63+facets.b*.37));
		// The cool crust extends beyond the glowing seams on every slope.
		// The basalt columns keep their darker core even on high ledges.
		float crust=smoothstep(.03,.31,fire);
		if(motion==63){
			vec3 column=mix(vec3(.029,.03,.046),vec3(.16,.144,.167),facets.b);
			base=mix(column,base,.33*shelf*smoothstep(.47,.81,noise));
		}
		charred*=mix(vec3(.82,.92,1.12),vec3(1.15,.84,.71),open)*(.76+.57*facets.a);
		base=mix(base,charred,crust*(.934+.039*min(hot_edge,1.)));
		float pulse=.92+.132*sin(p.y*.117+macro.b*11.1+wind*.93);
		light=vec3(2.78,.116+.214*heat+.157*chimney,.012+.026*chimney)*heat*smoothstep(.31,.92,fire)*pulse;
		light+=vec3(.148,.018,.006)*fire*fire*hot_edge;
		smoothness=.37+.15*dust.b+.23*fire;
		coat=.21+.13*noise;
	}
	vec3 a=normalize(abs(n.y)>.96?cross(n,vec3(0.,0.,1.)):cross(n,vec3(0.,1.,0.)));
	vec3 b=cross(n,a);
	normal=normalize(n+bed_normal+(a*bump.x+b*bump.y)*1.46);
