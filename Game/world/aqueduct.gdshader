shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// Calibrated to the same 15.6 m collars as the original two pressure tubes.
// Two radial components instead of a wrapped UV keep the crown seamless.
uniform float wind = 0.;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
uniform sampler2D fracture : repeat_enable, filter_linear_mipmap;
uniform vec3 trim : source_color;
uniform sampler2D skin : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D profile : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float waterline;
#include "ocean_swell.gdshaderinc"
varying vec4 zone;
varying vec3 p;
varying float freeboard;

void vertex(){
	zone=CUSTOM0;
	p=VERTEX;
	freeboard=p.y-waterline;
	// Match the actual triangle of the sea mesh across the glass. The
	// tubes are sampled every few metres, so do this only at the vertices.
	if(abs(freeboard)<6.) freeboard-=mooring(p.xz,wind).w;
}

float strip(float x,float w,float aa){
	return (1.-smoothstep(w-aa,w+aa,abs(x)))*min(1.,1.62*w/aa);
}
float gap(float s,float interval){return interval*(fract(s/interval+.5)-.5);}

void fragment(){
	if(UV.y<0.) discard;
	// Unrolled length along the road and angle along the perimeter.
	float s=UV.x;
	float u=atan(UV2.x,UV2.y+.00001)*.15915494;
	float m=96.*u;
	float du=clamp(10.2*length(fwidth(UV2)),.006,2.);
	float ds=clamp(fwidth(s)*.66,.006,2.);
	float aa=clamp(fwidth(UV.y)*.69,.006,1.8);
	// Longitudinal cables follow each lane. The transverse ribs wrap
	// the entire chamber even at a fork with two different angles.
	float housing=zone.r;
	float hoop=zone.a;
	float airlock=1.-smoothstep(.88-aa,.88+aa,UV.y);
	float seal=strip(UV.y-1.11,.106,aa)+strip(UV.y-1.51,.045,aa);
	float rail=gap(m,32.);
	float tube=gap(s,48.);
	float spar=strip(rail,.165,du);
	float run=strip(abs(rail)-.237,.038,du);
	float rib=strip(tube,.40,ds);
	float ring=strip(abs(tube)-.485,.069,ds);
	float seams=max(strip(gap(s,12.),.032,ds),strip(gap(m,8.),.028,du));
	float edge=max(airlock,rib*hoop);
	float frame=max(edge,spar*housing);
	float inlay=clamp(seal+hoop*ring+housing*run,0.,1.);
	float bolt=strip(abs(tube)-.202,.074,ds)*strip(gap(m,1.5),.084,du)*housing*hoop;
	float reflectance=pow(1.-clamp(abs(dot(NORMAL,VIEW)),.0,1.),3.);
	// World-locked caustics cover the widening glass above the jump arcs.
	vec2 q=(p.xz+vec2(.36,-.65)*p.y)*.0069;
	vec4 tide=texture(fields,q+vec2(.013,-.009)*wind);
	vec4 wave=texture(fracture,q*2.7+.17*tide.gr+vec2(.021,.016)*wind);
	float trace=smoothstep(.57,1.05,wave.b+.38*tide.g);
	vec3 steel=vec3(.047,.102,.136);
	vec3 blue=vec3(.031,.158,.205);
	vec3 glass=blue+vec3(.035,.21,.267)*(.11+.83*trace);
	vec3 lining=vec3(.1,.34,.43);
	vec3 albedo=mix(glass,steel,frame);
	vec3 glow=lining*(.197+.62*trace+.76*reflectance+.28*seams*housing);
	float alpha=clamp(.055+.019*tide.b+.064*trace+.139*reflectance+.34*seams*housing+frame+inlay,0.,1.);
	float rough=.135+.04*tide.g;
	float metal=.23+.37*frame;
	// Shallow chambers can expose the sky through the crown. Show the
	// wet edge turning around each branch, even from inside the tube.
	float rim_aa=clamp(.65*fwidth(freeboard),.025,.91);
	float height=freeboard+.11*(tide.r-.47)+.067*(wave.b-.5);
	float beadline=strip(height,.082,rim_aa);
	float waterfilm=(1.-smoothstep(.0,1.34+.48*tide.g,abs(height-.11)))*(.23+.71*trace);
	float rim=clamp(.65*beadline+.56*waterfilm,.0,.87);
	glow+=vec3(.39,.92,.89)*rim;
	alpha=mix(alpha,.88,rim);
	if(zone.g>.001){
		// Inset armour panels, longitudinal slits and twin rows of portholes.
		float x=gap(m,8.);
		float y=gap(s,12.);
		vec2 chart=vec2(s/12.+.5,m/8.+.5);
		vec4 stamp=texture(skin,chart);
		vec4 shape=texture(profile,chart);
		float shadow=shape.b;
		float portside=smoothstep(.57,.84,abs(UV2.x));
		float bay=step(.02,sin(floor(s/12.+.5)*1.57+1.));
		float d=length(vec2(x*.34,y*.176));
		float pitch=clamp(.65*fwidth(d),.006,.17);
		float window=portside*bay*(1.-smoothstep(.59-pitch,.59+pitch,d));
		float bead=strip(d-.65,.023,pitch)*portside*bay;
		float surround=(1.-smoothstep(.77-pitch,.77+pitch,d))*portside*bay;
		float led=strip(abs(x)-2.94,.075,du)*(1.-smoothstep(3.,4.7,abs(y)));
		float beam=strip(abs(x)-2.94,.228,du)*(1.-smoothstep(3.21,4.89,abs(y)));
		vec3 plate=mix(vec3(.103,.187,.241),vec3(.132,.34,.448),stamp.g);
		plate=mix(plate,vec3(.487,.603,.664),stamp.b);
		plate*=clamp(1.86*stamp.r,.0,1.64)*(.132+.868*shadow);
		plate=mix(plate,steel*.30,max(beam,surround));
		plate=mix(plate,blue,window);
		vec3 pilot=mix(vec3(.063,.614,1.15),trim,.22);
		vec3 lamp=pilot*(led+stamp.a*.79*(1.-surround))+lining*(.42*window*trace+1.26*bead);
		albedo=mix(albedo,plate,zone.g);
		glow=mix(glow,plate*.29+lamp,zone.g);
		alpha=mix(alpha,1.-.77*window,zone.g);
		metal=mix(metal,mix(.32,.79,stamp.b),zone.g);
		rough=mix(rough,.08+shape.a*.85,zone.g);
		// Differentiate the local chart in camera space. The surface only
		// stores position and normal so tangent seams cannot split the tiles.
		vec3 dvx=dFdx(VERTEX),dvy=dFdy(VERTEX);
		vec3 tx=cross(dvy,NORMAL),ty=cross(NORMAL,dvx);
		vec3 along=tx*dFdx(chart.x)+ty*dFdy(chart.x);
		vec3 over=tx*dFdx(chart.y)+ty*dFdy(chart.y);
		float scale=inversesqrt(max(1.e-10,max(dot(along,along),dot(over,over))));
		vec3 grain=((shape.r-.5)*along+(shape.g-.5)*over)*scale;
		NORMAL=normalize(NORMAL+.89*grain*zone.g*(1.-surround));
	}
	if(zone.b>.001){
		// An aerated current follows the descending galleries.
		vec2 chart=vec2(2.*u-.0027*s+.031*wind,s*.0124-.12*wind);
		vec3 mass=texture(fields,chart).rgb;
		vec3 f=texture(fields,chart*vec2(3.,2.15)-.23*mass.gr+vec2(-.144,.21)*wind).rgb;
		vec3 g=texture(fields,chart*vec2(8.,4.73)+.21*f.rb+vec2(.055,-.09)*wind).rgb;
		float foam=smoothstep(.35,.91,trace*.68+g.g*.52);
		float light=.53+.34*cos(u*6.283185-.871+.16*mass.r+.13*sin(.047*s));
		vec3 hue=mix(vec3(.002,.021,.058),vec3(.003,.394,.326),light);
		hue+=vec3(.03,.81,.76)*(.29+.89*f.g)*foam*light;
		albedo=mix(albedo,hue*.18,zone.b);
		glow=mix(glow,hue,zone.b);
		alpha=mix(alpha,1.,zone.b);
	}
	ALBEDO=mix(mix(albedo,steel,frame),trim,edge*.87)+.28*bolt;
	EMISSION=glow*(1.-frame)+trim*(.115*edge+1.68*inlay)+vec3(.27,.57,.62)*bolt;
	ALPHA=max(alpha,clamp(frame+inlay,0.,1.));
	METALLIC=metal;
	ROUGHNESS=rough;
}
