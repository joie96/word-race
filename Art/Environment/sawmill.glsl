// Interlocking plates over the walls of the jungle tracks.
Stamp press(vec2 p){
	float along=around(p.y+.83,6.);
	float across=around(p.x,6.);
	vec2 g=vec2(across,along);
	// The zigzags are anchored to the material rather than to slope.
	// Dark ink underneath the lap and a polished bevel along the lip.
	float bite=.93*abs(around(p.x,2.4));
	float k=along-.55+bite;
	float tooth=k*.731;
	float throat=abs(tooth);
	float tear=abs(across);
	float join=min(throat,tear*.81);
	float edge=smoothstep(.011,.046,join);
	float rim=smoothstep(.023,.039,join)*(1.-smoothstep(.043,.061,join));
	float shine=line(join-.049,.006);
	float ink=line(join,.018);
	float patina=1.-smoothstep(.028,.189,join);
	float z=-.009*(1.-edge)-.003*patina+.00047*rim;
	float ao=1.-.52*ink-.114*patina;
	float satin=.363+.17*patina-.126*rim;
	float metal=0.;
	// The long teeth have short alternating ochre and vanilla returns.
	float tongue=1.-smoothstep(.018,.021,abs(along-.561));
	float saw=smoothstep(-.003,.003,tooth)*(1.-smoothstep(.562,.57,along));
	float crown=smoothstep(-.951,-.939,along)*(1.-smoothstep(-.002,.002,tooth));
	float shade=hash(mod(floor((p+vec2(.0,.28+bite))/6.),2.));
	vec3 clay=mix(vec3(.348,.292,.195),vec3(.397,.354,.267),shade);
	vec3 color=mix(clay,vec3(.275,.228,.151),.335*crown);
	color=mix(color,vec3(.537,.446,.306),.79*saw);
	color*=1.-.51*ink-.093*patina+.093*rim+.243*shine-.114*tongue;
	// Very shallow double rule across the joint, aged at the leading end.
	float hair=line(throat-.107,.005)*smoothstep(.27,.34,tear);
	z-=.00044*hair;
	color*=1.-.136*hair;
	float glaze=1.-smoothstep(.342,.463,tear);
	vec2 pad=vec2(tear-.261,abs(along)-.946);
	float tongue_d=box(pad,vec2(.105,.232),.046);
	float socket=1.-smoothstep(-texel,texel,tongue_d);
	float chamfer=line(tongue_d,.011);
	float nut=length(vec2(pad.x,abs(pad.y)-.126));
	float safe_cap=1.-smoothstep(.041,.049,nut);
	float driver=hex(vec2(pad.x,abs(pad.y)-.126));
	float key=1.-smoothstep(.013,.018,driver);
	float lip=line(nut-.058,.007);
	float drill=line(pad.y,.023)*line(pad.x,.067);
	z+=-.0027*socket-.0023*chamfer+.0024*safe_cap-.002*key-.001*lip-.0012*drill;
	color=mix(color,vec3(.121,.108,.086),socket);
	color=mix(color,vec3(.714,.506,.207),safe_cap);
	color*=1.-.66*lip-.71*key-.62*chamfer-.54*drill;
	metal=.31*socket+.58*safe_cap;
	ao*=1.-.19*socket-.32*chamfer-.29*key;
	satin=mix(satin,.286,socket)-.11*safe_cap;
	float pin=line(tear-.103,.008)*smoothstep(1.48,1.58,abs(along));
	z-=pin*.00055;
	color*=1.-.23*pin-.019*glaze;
	return Stamp(z,ao,satin,color,metal);
}
