// The dry route through the tidal elevator. Polished runners border a
// removable, flush fitting access panel. The wet bypass keeps its glass.
Stamp press(vec2 p){
	float x=p.x;
	float y=around(p.y-2.8,12.);
	float t=abs(y);
	float edge=min(6.-t,abs(x-2.48));
	float trim=max(line(x-.088,.012),line(x-2.252,.014));
	float gap=line(edge,.023);
	float seam=1.-smoothstep(.007,.076,edge);
	float bright=line(edge-.056,.016);
	float z=-.009*seam-.002*gap-.0006*trim;
	float ao=1.-.61*gap-.081*seam;
	float satin=.341+.219*seam-.131*bright;
	float metal=.19;
	vec3 color=mix(vec3(.218,.218,.248),vec3(.183,.209,.266),smoothstep(.38,2.64,x));
	color*=1.-.78*gap-.186*seam+.253*bright-.286*trim;

	// Each group uses a long, rounded die. The centre of the web is
	// convex. Deep blue oxide sits in the rolled shoulder either side.
	float lane=x<5.?x:10.128-x;
	vec2 q=vec2(around(lane-1.144,.628),y);
	float web=box(q,vec2(.195,5.547),.176);
	float groove=1.-smoothstep(-.012,.011,web);
	float body=1.-smoothstep(-.112,.067,web);
	float lip=line(web-.012,.028);
	float crown=1.-smoothstep(-.151,-.042,web);
	float bead=line(web-.065,.009);
	float bank=step(.24,lane)*(1.-step(2.044,lane));
	z+=bank*(-.014*body-.0031*lip+.012*crown+.0009*bead);
	ao*=1.-bank*(.354*lip+.177*body);
	satin=mix(satin,.235+.29*lip+.091*body-.139*crown,bank*max(body,lip));
	metal+=bank*(.291*body+.314*crown);
	color=mix(color,vec3(.051,.065,.09)+vec3(.119,.152,.209)*crown,bank*groove);
	color*=1.+bank*(.44*bead-.53*lip);

	// Flanged oval-ended cover with a removable centre panel. Inset
	// ferrules on the corners and a zinc pull handle at both ends.
	vec2 cover=vec2(x-5.072,y);
	float frame=box(cover,vec2(2.119,5.564),.387);
	float lid=box(cover,vec2(1.562,4.35),.424);
	float door=1.-smoothstep(-.077,.026,lid);
	float valley=1.-smoothstep(-.117,.013,frame);
	float joint=min(abs(frame),abs(lid));
	float roll=1.-smoothstep(.016,.109,joint);
	float rubber=line(joint,.029);
	float glint=line(frame-.091,.016)+line(lid+.069,.013);
	z+=-.015*roll+.009*door+.004*valley-.003*rubber;
	ao*=1.-.49*rubber-.147*roll;
	color*=1.-.12*valley-.23*door-.71*rubber+.314*glint-.154*roll;
	color*=1.+.206*line(frame+.222,.01);
	metal+=.093*valley+.18*door;
	satin+=.176*rubber+.049*door-.06*valley-.067*glint;
	float latch=box(vec2(cover.x,t-4.916),vec2(.563,.122),.077);
	float recess=1.-smoothstep(-.031,.017,latch);
	float tongue=1.-smoothstep(-.112,-.043,latch);
	color=mix(color,vec3(.021,.027,.039),recess);
	color=mix(color,vec3(.284,.356,.418),tongue);
	metal+=.264*tongue;
	z+=-.008*recess+.008*tongue;
	ao*=1.-.21*(recess-tongue);
	vec2 stud=vec2(abs(cover.x)-1.738,t-5.113);
	float r=length(stud);
	float cap=1.-smoothstep(.089,.103,r);
	float hub=line(r-.129,.019);
	float key=1.-smoothstep(.03,.036,hex(stud));
	float washer=1.-smoothstep(.142,.179,r);
	z+=-.004*washer+.0067*cap-.004*key-.004*hub;
	color=mix(color,vec3(.446,.552,.601),cap);
	color*=1.-.72*key-.814*hub;
	satin=mix(satin,.229+.31*key,cap);
	ao*=1.-.31*hub-.361*key;
	metal+=.316*cap;
	return Stamp(z,ao,satin,color,metal);
}
