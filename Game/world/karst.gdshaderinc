// Rainforest limestone, carved straight through for the inverted road.
// UV2 = baked access to light from the sky and from nearby surfaces.
// Split the two scales so cavities remain readable below a long roof.
uniform int sector;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
uniform sampler2D bedding : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 face_tile;
uniform sampler2D face_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D face_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D face_arm : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform sampler2D carpet : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D carpet_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;


#ifdef NEAR_BOOM
#include "sightline.gdshaderinc"
#endif
varying vec3 world_p;
varying vec3 world_n;

void vertex(){
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	world_n=MODEL_NORMAL_MATRIX*NORMAL;
}

#include "projections.gdshaderinc"
#include "scans.gdshaderinc"
#include "stone_fields.gdshaderinc"
#include "watershed.gdshaderinc"

void fragment(){
#ifdef NEAR_BOOM
	if(blocks_car(VERTEX,CAMERA_POSITION_WORLD,FRAGCOORD.xy,false)) discard;
#endif
	bool sunset=sector==6;
	vec3 p=world_p;
	vec3 n=normalize(world_n);
	float d=length(VERTEX);
	vec3 w=projection_weights(p,n);
	vec3 mineral_p=stone_space(fields,p);
	vec3 m=mineral_p*.00439;
	vec3 broad=texture(fields,m.zy).rgb*w.x+texture(fields,m.xz).rgb*w.y+texture(fields,m.xy).rgb*w.z;
	float sky=smoothstep(.011,.857,UV2.x);
	float nearby=smoothstep(.043,.881,UV2.y);
	float damp=.816-.631*sky+.319*(broad.b-.5);
	// A coarser bed binds the detail across the entire mass.
	vec3 course=mineral_p*vec3(.0148,.0187,.0148);
	course.y+=.074*course.x-.096*course.z+.014*(broad.r-.5);
	course.xz+=.012*(broad.gb-.5);
	vec4 lx,ly,lz;
	fissures(bedding,course,w,lx,ly,lz);
	vec4 bed=lx*w.x+ly*w.y+lz*w.z;
	vec3 q=mineral_p*face_tile.x;
	q.y=-q.y-.072*q.x+.121*q.z;
	vec3 rock;
	vec3 material;
	vec3 slope;
	scan_stone(face_albedo,face_arm,face_normal,q,w,rock,material,slope);
	slope=(slope-n*dot(n,slope))*face_tile.z;
	const vec3 L=vec3(.213,.715,.072);
	float face=dot(rock,L)*face_tile.y;
	float micro=1.-smoothstep(122.,311.,d);
	float cleft=smoothstep(.29,.92,material.r);
	float patina=.61*bed.b+.17*broad.g+.22*bed.a;
	float bed_value=smoothstep(.28,.728,patina);
	float fracture=mix(.419,1.34,smoothstep(.55,1.38,face));
	vec3 amber=mix(vec3(.092,.066,.056),vec3(.355,.283,.192),bed_value);
	vec3 chalk=mix(vec3(.058,.071,.082),vec3(.373,.396,.346),bed_value);
	vec3 base=mix(chalk,amber,sunset?.66:.173);
	base*=mix(.811,1.,cleft)*mix(.89,fracture,.571+.302*micro);
	base*=mix(.669,1.074,smoothstep(.19,.89,bed.a));
	float green=smoothstep(.36,.86,.54*broad.g+.28*patina+.21*sky+.051*n.y);
	if(!sunset)green=max(green,smoothstep(.017,.106,rock.g-rock.b));
	base*=mix(vec3(1.),vec3(.673,.909,.398),green*.77);

	// Isolate patches of moss on ledges where daylight can reach them.
	// Keep the large shape independent of mip level. The normal scan
	// only changes the wet, close-up response.
	float slope_y=normalize(n+slope*.78).y;
	float growth=broad.r*.5+broad.b*.312+sky*.228+.149*n.y+.099*slope_y;
	float edge=growth+(.5-bed.a)*.219+(.93-min(1.3,face))*.077;
	float moss=smoothstep(.533,.676,edge)*smoothstep(-.77,-.064,n.y);
	if(moss>.003){
		vec3 spot=q*1.873+vec3(.295,.582,.167);
		vec3 tips=stone_sample(carpet,spot,w);
		vec3 tufts=rock_normal(carpet_normal,spot,w,n);
		vec3 pigment=mix(vec3(.018,.051,.003),vec3(.143,.299,.053),smoothstep(.021,.158,dot(tips,L)));
		base=mix(base,pigment*(.617+.481*bed_value),moss);
		slope=mix(slope,slope*.55+.41*tufts,moss);
	}
	float recess=.32+.68*nearby;
	float crown=1.-smoothstep(-.86,.137,n.y);
	float shade=smoothstep(.22,.74,.58*broad.g+.42*broad.r);
	// The underside receives the least of the reflected daylight.
	float interior=mix(.816-.308*crown,.943-.197*crown,shade);
	interior*=.61+.39*smoothstep(.11,.87,UV2.y);
	float bounce=(1.-sky)*recess*(.489+.341*interior)*interior;
	vec3 up=normalize(n+slope*(.241+.872*micro));
	float direction=dot(up,vec3(.412,.774,-.481));
	vec3 glaze=mix(vec3(.698,.885,.947),vec3(1.,.941,.831),sunset?.527:.198);
	float shine=clamp(.416+.321*direction+.243*bed.a,.168,.987);
	// Diffuse reflection from the road and the two tunnel mouths. The
	// reflected term uses the same cracks and occlusion as the lit side.
	EMISSION=base*glaze*bounce*(.076+.273*shine)*(.42+.58*cleft);
	ALBEDO=base*mix(.717*interior,1.,sky)*recess;
	NORMAL=normalize((VIEW_MATRIX*vec4(up,0.)).xyz)*(FRONT_FACING?1.:-1.);
	ROUGHNESS=mix(clamp(.221+.63*material.g-.177*damp,.33,.903),.788,moss);
	METALLIC=.018;
	AO=(.51+.49*cleft)*recess*mix(.593+.083*interior,1.,sky);
	CLEARCOAT=.044+.119*damp*(1.-moss);
	CLEARCOAT_ROUGHNESS=.308;
}
