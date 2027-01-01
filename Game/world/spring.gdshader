shader_type spatial;
// Shore shape and water depth follow the exact triangles of the active LOD.
// On frozen lakes two distinct layers of frost sit over the darker bed.
render_mode cull_back, diffuse_lambert;
#include "terrain_sample.gdshaderinc"
#include "stone_fields.gdshaderinc"
#include "scans.gdshaderinc"
#include "bank.gdshaderinc"
#include "pool_motion.gdshaderinc"
uniform sampler2D lake_ice : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D lake_cracks : hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D lake_orm : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D soil_scan : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D fields : repeat_enable,filter_linear_mipmap_anisotropic;
uniform float wind;
uniform vec3 deep_tint : source_color;
uniform bool frozen=false;
varying vec3 world_p;

void vertex(){
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	if(!frozen) {
		float offset=pond_ripple(world_p.xz,wind);
		world_p.y+=offset;
		VERTEX.y+=offset;
	}
}

void fragment(){
	vec2 s=UV*2.-1.;
	if(dot(s,s)>1.)discard;
	vec2 p=world_p.xz;
	float depth=max(0.,world_p.y-bottom(p));
	vec3 eye=normalize(CAMERA_POSITION_WORLD-world_p);
	float d=length(VERTEX);
	float fine=1.-smoothstep(127.,426.,d);
	vec2 surface_coords=stone_space(fields,world_p).xz;
	vec3 grain=texture(fields,surface_coords/71.).rgb;
	if(frozen) {
		// Subsurface fractures move with the angle of incidence while the
		// surface and windblown snow remain stationary in the world.
		vec2 chart=(surface_coords+grain.r*2.7)/46.;
		vec3 frost;
		vec3 orm;
		vec2 crack;
		scan_plane(lake_ice,lake_orm,lake_cracks,chart,dFdx(chart),dFdy(chart),true,frost,orm,crack);
		vec2 vein=crack*.5;
		float blue=frost.g;
		vec2 deep=surface_coords+2.7*grain.r-eye.xz*(1.9+1.23*grain.r)+.92*vein;
		vec2 cross_uv=mat2(vec2(.866,.5),vec2(-.5,.866))*deep/85.;
		float fissure=texture(lake_ice,cross_uv).g;
		float vein_mask=smoothstep(.35,.91,blue);
		vec3 snow=texture(soil_scan,surface_coords/54.+grain.r*.071).rgb;
		vec3 core=mix(deep_tint,vec3(.091,.564,.708),smoothstep(.06,.68,.59*fissure+.39*grain.g));
		core=mix(core,vec3(.53,.829,.907),.68*vein_mask+.26*smoothstep(.32,.89,fissure));
		float blown=texture(fields,surface_coords*vec2(.007,.042)).g;
		float snow_mask=1.-smoothstep(.82,3.98,depth+1.32-3.1*grain.r-2.32*blown);
		snow_mask=max(snow_mask,.8*smoothstep(.65,.92,blown*.74+grain.g*.26));
		vec3 surface=mix(core*(.63+.37*orm.r),snow*vec3(.89,.998,1.08),snow_mask);
		vec2 ripple=vein*(.27+.54*vein_mask)*fine;
		vec3 ice_normal=normalize(vec3(ripple.x,1.,ripple.y));
		float angle=1.-clamp(dot(eye,ice_normal),0.,1.);
		float reflectivity=(.047+.29*pow(angle,4.))*(1.-snow_mask);
		ALBEDO=mix(surface,vec3(.391,.621,.851),reflectivity);
		EMISSION=core*(.058+.096*vein_mask)*(1.-snow_mask);
		ROUGHNESS=mix(.108+.23*orm.g,.76,snow_mask);
		SPECULAR=.64-.41*snow_mask;
		NORMAL=normalize((VIEW_MATRIX*vec4(ice_normal,0.)).xyz);
	} else {
		vec2 slide=vec2(wind*.019,wind*.006);
		vec3 a=texture(fields,p*vec2(.047,.14)+slide+grain.rb*.053).rgb;
		vec3 b=texture(fields,p.yx*vec2(.097,-.058)-slide.yx-.058*a.rg).rgb;
		vec3 crest=texture(fields,p.yx*vec2(.227,.12)+slide+grain.gb*.033).rgb;
		vec2 ripple=((a.rg+b.gb-1.)+.71*(crest.gb-.5))*(.044+.29*fine);
		vec3 wave=normalize(vec3(ripple.x,1.,ripple.y));
		float angle=1.-clamp(dot(wave,eye),0.,1.);
		float fresnel=.021+.72*pow(angle,4.);
		vec4 roots=grassland(p);
		float peat=roots.r;
		float fringe=1.-smoothstep(.19,3.54,depth+.78*(a.r-.47)+.52*(b.b-.42));
		float wet=smoothstep(.048,1.72,depth);
		float clear=smoothstep(.035,.76,depth);
		// In the first few centimetres the viewer sees the bottom, not
		// a white foam border around a calm pool. Isolated sun flecks
		// on bare sand can reach closer to land than in the reed beds.
		fresnel*=clear*(1.-.83*roots.a);
		ripple*=.31+.69*clear;
		wave=normalize(vec3(ripple.x,1.,ripple.y));
		float caustic=(1.-smoothstep(.012,.061,abs(a.r+b.g-1.08)))*fine;
		float shallow=exp(-depth*(.33+.31*angle));
		vec2 ray=(surface_coords+ripple*depth*1.1-eye.xz*depth*.37)/18.;
		vec3 soil=texture(soil_scan,ray).rgb;
		vec3 beach=(.28+soil*.73)*vec3(.641,.928,.625);
		vec3 jade=mix(vec3(.015,.583,.434),vec3(.016,.517,.587),grain.r);
		vec3 water=mix(jade,deep_tint,smoothstep(1.7,14.4,depth+8.32*grain.y+3.26*grain.r-5.3));
		vec3 bed=mix(water,beach,shallow*(.55-.31*peat));
		vec3 silt=mix(vec3(.214,.121,.046),vec3(.052,.096,.037),peat*.89);
		silt*=.87+.28*roots.g+.53*(soil.r-.31)+.17*crest.g;
		vec3 reeds=mix(vec3(.236,.326,.139),vec3(.041,.239,.133),peat);
		bed=mix(bed,reeds,fringe*(.493+.268*peat));
		bed=mix(silt,bed,smoothstep(.011,.78+.91*peat,depth+.098*(a.g-.51)));
		bed+=vec3(.088,.121,.114)*caustic*(.35+.65*shallow)*clear;
		bed*=1.-.77*roots.a*(.716+.284*fringe);
		float wash=smoothstep(.44,.759,a.b*.39+b.r*.38+.21*grain.g)*(1.-wet)*clear;
		bed+=vec3(.174,.236,.214)*wash*(1.-peat*.93);
		float sheen=pow(max(0.,dot(wave,normalize(eye+vec3(.41,.84,.39)))),43.);
		float sparkle=pow(clamp(dot(normalize(vec3(.32,.68,.531)),reflect(-eye,wave)),0.,1.),91.);
		bed*=.86+.22*grain.r+.32*(a.g-.54)+.13*(b.g-.5);
		ALBEDO=mix(bed,vec3(.43,.731,.833),fresnel);
		EMISSION=bed*.108+vec3(.008,.025,.048)*wet+vec3(1.,.951,.829)*(sparkle*.86+.109*sheen)*fine*clear*(1.-.65*fringe)*(1.-.94*roots.a);
		ROUGHNESS=.158+.129*(1.-fine)+.198*fringe;
		SPECULAR=.67;
		NORMAL=normalize((VIEW_MATRIX*vec4(wave,0.)).xyz);
	}
}
