uniform sampler2D bough : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 wood_tile = vec4(0.);
uniform sampler2D wood_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D wood_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D wood_arm : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform sampler2D fields : filter_linear_mipmap, repeat_enable;
uniform int sector = 0;
uniform sampler2D foliage_light : filter_linear_mipmap,repeat_disable;
#include "heartwood.gdshaderinc"
#include "leaf_motion.gdshaderinc"

#ifdef NEAR_BOOM
#include "sightline.gdshaderinc"
#endif

void fragment(){
	if(skip_form(FRAGCOORD.xy,form_mask))discard;
	// Shadow cascades only need the matching, coverage-preserving cutout.
	vec4 leaf=slot<0?(IN_SHADOW_PASS?texture(silhouette,leaf_uv):texture(bough,leaf_uv)):vec4(1.);
	// Keep a thin petiole on a shoot viewed edge-on. This softens
	// only the alpha cut in the narrow centre of the paired sprigs.
	float axial=abs(fract(4.*leaf_uv.x)-.5);
	float petiole=(1.-smoothstep(.019,.059,axial))*smoothstep(.19,.31,fract(2.*leaf_uv.y));
	float shallow=1.-abs(dot(NORMAL,VIEW));
	if(slot<0 && !shrub && !palmette && !acacia && !IN_SHADOW_PASS)
		leaf.a+=min(.239,leaf.a*1.52)*petiole*shallow;
	ALPHA=leaf.a;
	ALPHA_SCISSOR_THRESHOLD=leaf_cutoff(leaf_uv);
	if(!IN_SHADOW_PASS){
#ifdef NEAR_BOOM
		if(blocks_car(VERTEX,CAMERA_POSITION_WORLD,FRAGCOORD.xy,false)) discard;
#endif
		vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
		vec3 grain=texture(fields,world_p.xz*.052+world_p.y*.014).rgb;
		vec3 base=vec3(0.);
		vec3 back=vec3(.0);
		float high=clamp(local_p.y/height,0.,1.15);
		float occ=.54+.42*high;
		if(slot<0 && !shrub && !palmette){
			// A shoot keeps its own normal, softly biased out of the crown.
			// Use a low-frequency colour wash for the transition from cool
			// sheltered leaves to yellow-green new growth on the outside.
			vec4 stamp=texture(foliage_light,leaf_uv);
			float blade=1.-fract(leaf_uv.y*2.);
			vec3 outward=normalize(vec3(local_p.x,height*.21,local_p.z));
			vec3 shape=normalize(mix(n,outward,.294)+vec3(.0,.239,.0));
			vec2 relief=vec2(2.,-2.)*(stamp.rg-.5);
			float focus=1.-smoothstep(68.,205.,length(VERTEX));
			n=normalize(shape+growth_gradient(world_p,shape,leaf_uv,relief)*(.273+.986*focus));
			float edge=clamp(.17+.49*high+.46*length(local_p.xz)/(.53*height),.0,1.);
			float sun=clamp(.22*seed+.49*grain.r+.32*edge+.17*blade,.0,1.);
			float lime=smoothstep(.394,.93,sun);
			vec3 tint=mix(vec3(.379,.737,.964),vec3(1.132,1.172,.918),lime);
			if(sector==5){
				float autumn=smoothstep(.57,.84,seed*.56+.44*grain.r);
				tint=mix(tint,vec3(3.21,.515,.117),autumn);
			}
			float open=clamp(.38*edge+.23*blade+.18*high+.413*grain.b,.0,1.);
			float underside=mix(.456,1.071,open);
			base=leaf.rgb*tint*underside*(.64+.57*stamp.b);
			occ=(.27+.79*stamp.b)*(.562+.396*open);
			back=base*vec3(.886,1.109,.649)*(.541+.496*stamp.a);
			ROUGHNESS=clamp(.82-.55*stamp.a,.337,.876);
			EMISSION=base*vec3(.117,.155,.112)*(.661+.339*open);
		}else if(slot==38 && !acacia && !shrub && !palmette){
			base=mix(vec3(.031,.014,.006),vec3(.246,.102,.016),.63*grain.b+.29*high);
			ROUGHNESS=.694;
			EMISSION=base*.061;
		}else if(slot<0){
			// Blend the leaf normal with the crown direction and the folded
			// surface of the bough. Avoid black backs on thin double-sided leaves.
			vec3 outwards=normalize(vec3(local_p.x,height*.33,local_p.z));
			n=mix(n, outwards,.39);
			n=normalize(n+vec3(.13*(grain.g-.51),.31,.21*(grain.b-.47)));
			float yellow=smoothstep(.57,.84,seed*.56+.44*grain.r);
			// The second sheet contains the tangent of each scanned leaf
			// rotated into the folded bough, contact shade and waxy finish.
			vec4 stamp=texture(foliage_light,leaf_uv);
			float focus=1.-smoothstep(68.,243.,length(VERTEX));
			vec2 slope=(stamp.rg-.5)*vec2(2.,-2.);
			n=normalize(n+focus*growth_gradient(world_p,n,leaf_uv,slope)*.94);
			occ*=.47+.61*stamp.b;
			float fresh=clamp(.19+.62*seed+.43*grain.r,.0,1.);
			vec3 tint=mix(vec3(.487,.815,1.083),vec3(.977,1.272,.754),fresh);
			vec3 fall=mix(vec3(1.,.989,.814),vec3(3.21,.496,.13),yellow);
			vec3 palette=sector==5?fall:tint;
			if(shrub){
				// Cool blue-green in the folded heart, a warmer, waxy end
				// on each blade. Keep detail on sun-facing pinnae.
				float unfurled=smoothstep(.094,.967,UV2.x);
				float lime=clamp(.27*seed+.43*grain.r+.347*unfurled,.0,1.);
				palette=mix(vec3(.228,.371,.713),vec3(.976,.901,.633),lime);
				occ*=.753+.247*unfurled;
			}
			if(palmette){
				float tip=clamp(UV2.x,0.,1.);
				float sun=clamp(seed*.41+tip*.21+.093+grain.r*.316,.0,1.);
				palette=mix(vec3(.33,.493,.829),vec3(1.073,.724,.571),sun);
			}
			vec3 shadeleaf=mix(vec3(.279,.583,.641),vec3(1.197,1.192,1.),min(1.,high));
			base=leaf.rgb*palette*shadeleaf*(.61+.62*stamp.b);
			if(palmette){
				float facing=abs(dot(NORMAL,VIEW));
				float rim=1.-smoothstep(.043,.744,facing);
				base*=mix(vec3(.942,1.,1.214),vec3(1.17,1.087,1.098),rim);
			}
			back=base*vec3(.841,1.14,.431)*(.64+.36*stamp.a);
			if(shrub)back*=vec3(.87,.75,1.08);
			ROUGHNESS=clamp(.85-.539*stamp.a,.357,.84);
			EMISSION=base*vec3(.093,.14,.085)*(.5+.5*high);
		} else if(old_growth && (slot==13 || acacia)){
			vec3 detail_n;
			float rough,wet;
			heartwood(world_p,UV2,n,UV.y,seed,length(VERTEX),base,detail_n,occ,rough,wet);
			if(acacia && slot==58)base*=vec3(.813,.874,1.);
			if(acacia && slot==29)base=mix(base,vec3(.093,.242,.046),.79);
			n=detail_n;
			ROUGHNESS=rough;
			EMISSION=base*.064;
		} else if(palmette){
			// A single grain chart follows the bent spine, including the
			// flared foot. Keep the two sides of the wrap one repeat apart.
			if(slot==13){
				vec2 wood=UV2*vec2(1.,-1.)+seed*vec2(.91,.711);
				vec3 bark=texture(wood_albedo,wood).rgb;
				vec3 relief=texture(wood_arm,wood).rgb;
				vec2 slope=(texture(wood_normal,wood).rg-.5)*wood_tile.z;
				float tone=dot(bark,vec3(.213,.715,.072))*wood_tile.y;
				float soft=smoothstep(.22,1.77,tone+(grain.g-.51)*.24);
				vec3 tanwood=mix(vec3(.053,.027,.016),vec3(.523,.304,.14),soft);
				base=tanwood*mix(vec3(.82,.83,.97),vec3(1.05,1.,.92),seed);
				base=mix(base,vec3(.107,.166,.027),.61*smoothstep(.813,.962,high));
				float close=1.-smoothstep(68.,205.,length(VERTEX));
				n=normalize(n+growth_gradient(world_p,n,wood,slope)*(.54+.42*close));
				occ=(.27+.73*relief.r)*(.26+.74*UV.y);
				ROUGHNESS=.41+.51*relief.g;
			}else{
				float stripe=clamp(.17+.37*grain.g+.33*n.y+.24*seed,.0,1.);
				base=slot==31?mix(vec3(.067,.104,.026),vec3(.379,.338,.073),stripe):
								mix(vec3(.112,.039,.018),vec3(.487,.233,.039),stripe);
				occ=.28+.64*UV.y;
				ROUGHNESS=.57+.21*grain.b;
			}
			EMISSION=base*.046;
		} else {
			// Project across the trunk so a bent tree does not get a stretched
			// cap. The warm ochre bands remain readable through the foliage.
			vec2 uv=(abs(n.x)>abs(n.z)?world_p.zy:world_p.xy)*wood_tile.x;
			uv.y*=-.71;
			vec3 bark=texture(wood_albedo,uv).rgb;
			vec3 relief=texture(wood_arm,uv).rgb;
			vec2 detail=(texture(wood_normal,uv).rg-.5)*wood_tile.z;
			float grain_luma=dot(bark,vec3(.2126,.7152,.0722))*wood_tile.y;
			float seam=smoothstep(.42,1.67,grain_luma+.23*(grain.r-.5));
			base=mix(vec3(.026,.012,.009),vec3(.326,.137,.041),seam);
			if(slot==31)base=mix(base,vec3(.034,.12,.021),.66);
			else if(slot==34)base*=1.24;
			float moss=smoothstep(.44,.74,grain.r*.56+seam*.31+.31*n.y);
			base=mix(base,vec3(.064,.142,.019),moss*.71);
			vec3 slope=abs(n.x)>abs(n.z)?vec3(0.,detail.yx):vec3(detail,0.);
			n=normalize(n+slope-n*dot(slope,n));
			occ=(.58+.32*seam)*(.27+.73*relief.r);
			ROUGHNESS=.42+.47*relief.g;
		}
		ALBEDO=base;
		NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
		BACKLIGHT=back;
		AO=occ;
		METALLIC=.0;
		SPECULAR=.24;
	}
}
