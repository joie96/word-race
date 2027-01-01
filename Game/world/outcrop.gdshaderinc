// Terrain, solid rock faces and the hand-painted cliff arches are
// non-coated. Keep the same bedding, soil, ice and caustics as the
// mixed material, without all the animated machinery in these passes.
#define DRY_GROUND
// Surface of small lakes, in the coordinates used to carve their bed.
uniform vec4 lake_centre=vec4(0.);
uniform vec4 lake_chart=vec4(0.);
#include "world_inputs.gdshaderinc"
// Position masks are linear data. R is vegetation/submerged reef,
// G is industry or masonry, B is talus and A is wind deposition.
uniform bool toured_surface = false;
uniform sampler2D deposits : hint_default_black, repeat_disable, filter_linear_mipmap;
#include "scans.gdshaderinc"
#include "bank.gdshaderinc"
#include "geology.gdshaderinc"
#include "forest_floor.gdshaderinc"

// Ripples, fragments and the contact shadow stay fixed to the bed.
// Only the refracted sunlight moves. In particular keep the ripple
// slopes visible from above, even on the shaded side of the city.
void ocean_floor(vec3 p,vec3 n,vec4 site,float depth,out vec3 base,out vec3 normal,
				 out float occlusion,out float rough,out vec3 light){
	mat2 turn=sector==7 ? mat2(vec2(.8,.6),vec2(-.6,.8))
						: mat2(vec2(.6,-.8),vec2(.8,.6));
	vec2 q=turn*p.xz;
	vec4 hydro=survey_at(p.xz)-.5;
	// Warp the flow over tens of metres. Fine noise in these coordinates
	// would fold adjacent crests into each other and blur the mip selection.
	vec2 flow=vec2(textureLod(fields,p.xz*.0032,5.).r,
		textureLod(fields,q*.0041+vec2(.21,.57),5.).g)-vec2(.4,.49);
	vec2 bed=q+flow*13.+hydro.bg*3.76;
	vec3 banks=texture(fields,bed*vec2(.0031,.0068)).rgb;
	vec3 flecks=texture(fields,bed*.0193+vec2(.31,.09)).rgb;
	float ambient=sky_exposure(p.xz);
	float fine=1.-smoothstep(66.,265.,depth);

	// Coral pieces at the margins interrupt the sand rather than
	// fading into a uniform green. Exposed slopes retain the gravel.
	vec3 coral;
	vec3 coral_arm;
	vec2 chips;
	vec2 reef_uv=(p.xz+flow*5.2)*soil_tile.x*.49;
	scan_plane(soil_albedo,soil_arm,soil_normal,reef_uv,dFdx(reef_uv),dFdy(reef_uv),false,coral,coral_arm,chips);
	coral*=soil_tile.y;
	float pebble=dot(coral,vec3(.213,.715,.072));
	float slope_mask=smoothstep(.56,.966,n.y);
	float bank=.59*banks.r+.24*banks.g+.17*flecks.r+.19*flow.x;
	float edge=bank+.18*(slope_mask-.71)+.11*(ambient-1.)-.074*clamp(pebble-1.,-.6,1.);
	if(toured_surface)edge+=.24*(site.a-.5)-.20*site.r-.11*site.b+.06*site.g;
	edge+=.168*hydro.g-.118*hydro.r-.112*hydro.a+.12*hydro.b;
	float sand=smoothstep(.343,.529,edge)*slope_mask;
	float fringe=smoothstep(.23,.41,edge)*(1.-sand);

	// The long axis of the 30 m beach scan crosses the current. Its
	// filtered GL normals describe the broken crests and their lee sides.
	vec2 uv=bed*vec2(.67,.46)*cast_tile.x;
	vec3 grains;
	vec3 sand_arm;
	vec2 dunes;
	scan_plane(cast_albedo,cast_arm,cast_normal,uv,dFdx(uv),dFdy(uv),false,grains,sand_arm,dunes);
	grains*=cast_tile.y;
	dunes.y*=-1.;
	vec3 arm=mix(coral_arm,sand_arm,sand);
	vec2 slope=mix(chips*vec2(1.,-1.)*soil_tile.z,
		transpose(turn)*dunes*cast_tile.z,sand);
	vec3 relief_normal=vec3(slope.x,0.,slope.y);
	normal=normalize(n+(relief_normal-n*dot(n,relief_normal))*(.51+.43*fine));

	vec3 shell=sector==7 ? vec3(.434,.514,.435) : vec3(.412,.492,.376);
	vec3 reef=sector==7 ? vec3(.029,.121,.155) : vec3(.043,.142,.133);
	vec3 shoal=mix(reef,vec3(.102,.29,.26),smoothstep(.23,.74,banks.b)*(.42+.58*flecks.g));
	shoal=mix(shoal,vec3(.178,.273,.237),fringe*(.29+.57*flecks.b));
	if(toured_surface){
		float reef_edge=smoothstep(.09,.79,site.r+.2*flecks.g-.11);
		shoal*=mix(vec3(1.),vec3(.87,1.26,.94),reef_edge);
		shoal*=1.-.19*site.g;
	}
	shoal*=clamp(1.+(coral-1.)*(.72+.24*fine),vec3(.37),vec3(2.07));
	vec3 sand_color=shell*(1.+(grains-1.)*cast_tile.w);
	float crest=(.54*dunes.y+.19*dunes.x)*(.68+.32*fine);
	sand_color*=clamp(1.+crest,.58,1.38);
	shoal*=1.+vec3(.335,.191,.043)*hydro.b;
	sand_color*=1.+vec3(.416,.324,.213)*hydro.g;
	vec3 surface=mix(shoal,sand_color,sand);
	float cavity=.29+.71*arm.r;
	base=surface*(.18+.82*ambient)*cavity*(.77+.34*banks.b+.17*flecks.g);
	occlusion=ambient*cavity;
	rough=clamp(.24+.64*arm.g,.46,.96);
	// Soft blue bounce inside shadowed channels, with a warmer shelf
	// facing the water. Retain the root shadows under sessile corals.
	light=base*vec3(.05,.163,.233)*(.52+.48*slope_mask);
}

#ifdef NEAR_BOOM
#include "form_mix.gdshaderinc"
#endif

void vertex(){
#ifdef NEAR_BOOM
	form_mask=form_coverage(VERTEX_ID,MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
#endif
	slot = int(clamp(floor(UV.x),0.,38.));
	local_p = VERTEX;
	seed = fract(sin(dot(MODEL_MATRIX[3].xz,vec2(.73,.58)))*193.);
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
	// Smooth normals can point almost parallel to the triangle at the
	// inside of a sharp ledge. Avoid sampling a projection that collapses
	// into a line on that face while preserving soft transitions elsewhere.
	vec3 area=cross(dFdx(p),dFdy(p));
	vec3 plane=abs(area)*inversesqrt(max(1.e-24,dot(area,area)));
	vec3 axis=ab*smoothstep(vec3(.034),vec3(.385),plane)+.062*plane;
	vec3 weights=axis*axis;
	weights=max(vec3(.0),weights*weights-vec3(.0051));
	weights/=max(.000001,dot(weights,vec3(1.)));
	vec3 normal=n;
	int i=slot;
	vec3 base=vec3(0.);
	vec3 light=vec3(0.);
	float smoothness=.38;
	float metal=.23;
	float ao=1.;
	float coat=.18;
	float change=.83+seed*.32;
	bool jungle=GEOLOGY==6 || GEOLOGY==14;
	bool japan=GEOLOGY==5 || GEOLOGY==10;
	bool glass=GEOLOGY==9 || GEOLOGY==13;
	bool lava=GEOLOGY==10;
	bool underwater=GEOLOGY==7 || GEOLOGY==12;
	vec4 site=vec4(0.,0.,0.,.5);
	if(toured_surface){
		vec2 uv=((p.xz-relief_corner)/cell_size+.5)/vec2(textureSize(deposits,0));
		site=texture(deposits,uv);
	}
	if(underwater && terrain){
		ocean_floor(p,n,site,length(VERTEX),base,normal,ao,smoothness,light);
		metal=.015;
	}else{
#include "minerals.gdshaderinc"
		if(jungle && terrain){
			// Root contact is baked into the diffuse colour by minerals.
			// The litter changes surface detail without erasing that gradient.
			float lush;
			float occlusion;
			float rough;
			vec3 bed;
			vec3 top=n;
			leaf_litter(mineral_p,top,bed,occlusion,rough,lush);
			float depth=length(VERTEX);
			float near=1.-smoothstep(135.,344.,depth);
			float ground=smoothstep(.047,.69,n.y+.134*(macro.g-.5));
			float layers_here=.352+.486*ground+.127*lush;
			float value=dot(bed,vec3(.243,.682,.075));
			float indirect=1.-smoothstep(.17,.883,ao);
			// Use both the mixed humus and a forest-floor scan. The drier,
			// tawny islands merge back into green around each drainage line.
			float broken=smoothstep(.316,.821,.54*survey.a+.64*survey.g-.31*weather.r+.19*wash.x+.18*(value-.145));
			vec2 yard=p.xz*soil_tile.x*.423;
			vec3 detritus=texture(soil_albedo,yard+.048*silt).rgb*soil_tile.y;
			vec3 mulch=clamp(detritus*.62+vec3(.39),vec3(.61),vec3(1.45));
			bed*=mix(vec3(.76,1.146,.84),vec3(1.49,.89,.693)*mulch,broken);
			bed*=1.-.192*stream;
			base*=mix(vec3(.73,1.024,.82),vec3(1.404,.921,.746),broken);
			rough=mix(rough,.405,stream*.77);
			vec3 hue=sector==6?vec3(1.,.959,.86):vec3(.764,1.,.913);
			// Preserve the painted green of each world below the scanned
			// surface and its shaded contacts, especially beneath the trees.
			base=mix(base,base*(.294+value*4.18)*.495+bed*(1.-.734*indirect)*.67,layers_here*near);
			if(toured_surface){
				float wet=site.r*ground*(.52+.48*lush);
				base*=mix(vec3(1.13,.97,.89),vec3(.68,1.11,.93),wet);
				rough=max(.25,rough-.17*wet);
			}
			light+=hue*base*(.087+.388*indirect);
			normal=normalize(mix(normal,top,layers_here*near));
			ao*=mix(1.,occlusion,near);
			smoothness=mix(smoothness,rough,near);
		}else{
			weathering(mineral_p,n,macro.rgb,weights,site,shelf,length(VERTEX),base,normal,ao,smoothness);
		}
		if(terrain && (GEOLOGY==8 || GEOLOGY==11) && bank_footprint.w>0.){
			riverbank(p,n,wash.xy,dust.b,base,normal,ao,smoothness);
		}
		if(motion==63){
			float exposure=smoothstep(.04,1.,UV.y);
			ao*=.38+.62*exposure;
			base*=.74+.26*exposure;
			if(GEOLOGY==0){
				float vein=sin(mineral_p.y*.251+macro.r*2.83+facets.a*.39+p.x*.027+p.z*.013);
				base*=mix(vec3(.823,.79,.792),vec3(1.37,1.096,.998),smoothstep(-.86,.71,vein));
			}
		}
	}
	if(underwater && world_p.y < (sector==7?-10.6:-27.6)){
		vec3 refracted=terrain ? vec3(.103,.459,.679) : vec3(.04,.31,.52);
		light+=base*refracted*ocean_light(p)*max(0.,n.y+.51);
	}
	NORMAL=normalize((VIEW_MATRIX*vec4(normal,0.)).xyz)*(FRONT_FACING?1.:-1.);
	ALBEDO=base;
	EMISSION=light;
	METALLIC=metal;
	ROUGHNESS=smoothness;
	AO=ao;
}
