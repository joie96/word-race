shader_type spatial;
render_mode cull_disabled;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
uniform sampler2D fracture : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D embers : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D crust_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wind = 0.;
uniform int sector = 0;
uniform bool classic_site = true;
uniform vec4 openings[16];
uniform int mouths = 0;
uniform vec4 harbour = vec4(0.);
uniform sampler2D soundings : repeat_disable, filter_linear;
varying float swell_m;
varying vec3 world_p;
#include "ocean_swell.gdshaderinc"

void vertex(){
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	swell_m=0.;
	if(classic_site && sector==6){
		// A small pool at the bottom of Jade Caldera, separate from the
		// canopy waterways. The connecting strip remains below the terrain.
		vec2 q=world_p.xz-vec2(398.,-268.);
		float r=length((q-vec2(.084*q.y,0.))/vec2(221.,249.));
		VERTEX.y-=166.*(1.-smoothstep(.676,1.124,r));
	}
	float amp = sector==10?.43:.77;
	if(sector==12 || sector==7){
		swell_m=ocean_height(world_p.xz,wind);
		VERTEX.y+=swell_m;
	}else{
		VERTEX.y+=amp*(.72*sin(world_p.x*.056+wind*.77)+.31*cos(world_p.z*.11-wind*.76));
	}
}
void fragment(){
	RADIANCE=vec4(0.);
	vec2 p=world_p.xz;
	float coast=2000.;
	for(int j=0;j<mouths;j++){
		vec2 delta=p-openings[j].xy;
		float along=dot(delta,openings[j].zw);
		coast=min(coast,dot(delta,delta)-along*along);
	}
	if(harbour.z>0.){
		// The same implicit clearance envelope at the actual displaced
		// water triangle. In particular this covers an oblique branch
		// below the surface whose centreline never crosses sea level.
		vec2 sounding=texture(soundings,(p-harbour.xy)/harbour.zw).rg;
		float delta=sounding.r*1780.-480.+swell_m*(sounding.g*176.-88.+swell_m);
		float edge=14.8+(delta+9.)/34.;
		coast=edge*max(edge,0.);
	}
	if(coast<219.0)discard;
	vec4 tide=texture(fields,p*.0041+wind*.0012);
	vec4 foam=texture(fracture,p*.021+vec2(wind*.008,wind*.0023)+tide.rg*.1);
	vec4 swell=texture(fracture,p.yx*.037-vec2(wind*.0031,wind*.0042));
	vec2 gradient=(foam.xy+swell.xy-1.)*.95+.055*(tide.xy-.5);
	vec3 normal=normalize(vec3(gradient.x,1.,gradient.y));
	NORMAL=normalize((VIEW_MATRIX*vec4(normal,0.)).xyz);
	float white=smoothstep(.86,1.3,foam.b+swell.b+.1*tide.g);
	if(sector==10){
		float heat=smoothstep(.29,.77,tide.r*.61+.37*foam.a+.23*swell.b);
		vec2 flow=p*.0198+(tide.rg-.5)*.49+vec2(.017,-.008)*wind;
		vec2 slag=texture(crust_normal,flow).rg*2.-1.;
		float hot=sqrt(texture(embers,flow).r);
		float lava=clamp(.802*heat+.46*foam.b+.27*white+.576*hot,0.,1.);
		NORMAL=normalize((VIEW_MATRIX*vec4(normal+vec3(slag.x,0.,-slag.y)*.46,0.)).xyz);
		ALBEDO=mix(vec3(.067,.029,.026),vec3(.585,.072,.018),heat);
		EMISSION=vec3(3.21,.23,.015)*pow(lava,3.)+vec3(1.3,.51,.01)*pow(lava,12.);
		ROUGHNESS=.42+tide.r*.33;
	}else if(sector==7 || sector==12) {
		float margin=1.-smoothstep(215.,391.,coast);
		// Interact with the concrete caisson at the spiral. Varying
		// contours of foam peel away from the buttress with each swell.
		float radius=length(p-vec2(173.,-395.));
		float shoreline=sector==7?radius-122.31:length(p-vec2(212.18,-258.86))-185.1;
		// In the tour, wrap the foam around the actual pressurised
		// entrances instead of the two historic shoreline shapes.
		if (!classic_site) shoreline=sqrt(max(0.,coast))-14.8;
		float coast_bias=1.-smoothstep(1.48,18.,abs(shoreline));
		vec2 flow=p+vec2(17.,12.)*(tide.rg-.5);
		vec2 t0=vec2(.781,.624);
		vec2 t1=vec2(-.563,.827);
		vec2 stretch=vec2(dot(t0,flow),dot(t1,flow));
		vec4 swell2=texture(fields,stretch*vec2(.0091,.021)+vec2(-.0017,-.015)*wind);
		vec2 ripples=texture(fields,vec2(p.x*.109,p.y*.296)+vec2(.032,.086)*wind).rg-.5;
		vec2 ripple2=texture(fields,stretch*vec2(.057,.279)-wind*vec2(.019,.065)).rg-.5;
		// Moving groups of crests, not two infinite straight wave trains.
		// Use low mips for the heading so the phase survives an oblique
		// view from a high bridge. The displaced mesh still drives boats.
		vec2 shoals=textureLod(fields,stretch*.00273+vec2(.219,.81)+vec2(.0021,-.00093)*wind,4.7).rg-vec2(.40,.49);
		vec2 current=textureLod(fields,vec2(p.y-.39*p.x,p.x+.54*p.y)*.00537+vec2(.19,.62)-vec2(.0009,.0063)*wind,5.2).rg-vec2(.40,.49);
		float swell0=dot(p,t0)*.112+wind*.79+13.2*shoals.x+3.1*current.y;
		float swell1=dot(p,t1)*.233-wind*.702+11.9*current.x-8.3*shoals.y;
		vec2 crosswind=vec2(.068,.998);
		float swell3=dot(p,crosswind)*.163+wind*.619-7.3*current.y+5.9*shoals.x;
		vec3 group=smoothstep(vec3(-.19),vec3(.21),vec3(current.x,shoals.x,shoals.y-current.x));
		vec2 wave=t0*(.009+.033*group.x)*cos(swell0)+t1*(.008+.032*group.y)*cos(swell1);
		wave+=crosswind*(.005+.023*group.z)*cos(swell3);
		vec2 n=gradient*.166+wave+.142*ripples+.179*ripple2;
		float pattern=.367*tide.r+.362*swell2.r+.218*swell2.g+.048*tide.b;
		float surface=smoothstep(.15,.83,pattern);
		float cream=smoothstep(.512,1.139,foam.b*.55+swell.b*.36+.46+.13*ripples.x);
		float roll=cos(.812*shoreline+wind*1.683+foam.a*2.9);
		float collar=(.18+.519*cream+.254*roll)*(1.-smoothstep(.0,7.63,abs(shoreline)));
		float curl=1.-smoothstep(1.28,5.46,abs(shoreline+.18*roll+1.53*current.x-.45));
		float energy=clamp(cream*.029+margin*(.21+white*.43+foam.a*.33)
			+collar+(.241+.245*ripples.x)*curl+.214*coast_bias*cream,.0,1.);
		bool above=CAMERA_POSITION_WORLD.y>world_p.y;
		vec3 sea=sector==7 ? mix(vec3(.001,.043,.097),vec3(.003,.198,.22),surface)
			: mix(vec3(.002,.018,.032),vec3(.005,.102,.107),surface);
		vec3 frost=vec3(.686,.881,.91);
		if(above){
			if(sector==12)n*=vec2(1.11,1.26);
			NORMAL=normalize((VIEW_MATRIX*vec4(n.x,1.,n.y,0.)).xyz);
			ALBEDO=mix(sea,frost,energy);
			// Unresolved capillary waves scatter the distant sun streak.
			float distant=smoothstep(.32,4.6,max(length(dFdx(p)),length(dFdy(p))));
			ROUGHNESS=.166+.31*energy+.039*swell2.r+.067*distant;
			EMISSION=sea*vec3(.035,.14,.12);
			METALLIC=.19;
			SPECULAR=.48;
			CLEARCOAT=.62;
			CLEARCOAT_ROUGHNESS=.23;
			if(sector==12){
				// Cool skylight in the troughs. Narrow warm glints stay on
				// the long swells in the direction of the sunset.
				float sparkle=clamp(.27+surface*.94+.81*wave.x,0.,1.);
				vec3 fill=mix(vec3(.006,.091,.149),vec3(.029,.326,.329),sparkle);
				RADIANCE=vec4(fill,.827);
				EMISSION+=fill*vec3(.024,.141,.129)*(1.-energy);
				ALBEDO=mix(sea*vec3(.74,1.08,1.07),frost,energy);
				CLEARCOAT=.34;
				ROUGHNESS+=.038;
				SPECULAR=.419;
			}
		} else {
			NORMAL=normalize((VIEW_MATRIX*vec4(-n.x,-1.,-n.y,0.)).xyz);
			// The underside fills the view from the banked diving tube.
			// Keep broad pools of sunlight across many small wave crests
			// instead of repeating a bright lattice every 27 metres.
			vec2 chart=stretch*vec2(.0021,.0032)+wind*vec2(-.0008,.00061);
			vec3 sky=texture(fields,chart).rgb;
			vec2 bend=vec2(sky.r,tide.r)-.5;
			float glow=smoothstep(.15,.83,.5*sky.r+.24*tide.r+.26*swell2.r);
			float thread=texture(fracture,stretch*.014+.17*bend+wind*.003).b;
			float bloom=smoothstep(.68,1.31,thread+.49*foam.b+.23*sky.g);
			float shafts=(.046+.32*glow+.135*sky.g)*(.52+.92*tide.g)+(.13+.31*glow)*bloom;
			ALBEDO=sea;
			ROUGHNESS=.25;
			EMISSION=sea*1.05+vec3(.16,.62,.91)*shafts;
			// A foam fringe visible from below gives shallow glazed
			// crossings a legible edge below the exposed part of the tube.
			if(!classic_site){
				float wash=energy*(1.-smoothstep(.22,4.52,shoreline));
				EMISSION+=vec3(.21,.56,.52)*wash;
				ALBEDO=mix(ALBEDO,frost,wash*.33);
			}
		}
	}else{
		vec3 blue=sector==6 || sector==14 ?vec3(.018,.135,.12):vec3(.018,.104,.181);
		ALBEDO=mix(blue*(.74+.61*tide.r),vec3(.71,.91,.94),white*.56);
		METALLIC=.28;
		ROUGHNESS=.14+.149*swell.a;
		SPECULAR=.68;
		CLEARCOAT=.95;
		CLEARCOAT_ROUGHNESS=.14;
	}
}
