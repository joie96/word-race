// The root field is defined on a square survey in world metres. Outside
// the cropped basin there is no water table, even on a lower dune.
uniform vec4 bank_footprint=vec4(0.);
uniform sampler2D bank_roots : hint_default_black, repeat_disable, filter_linear_mipmap_anisotropic;

vec4 grassland(vec2 p){
	return texture(bank_roots,(p-bank_footprint.xy)*bank_footprint.z+.5);
}

#ifdef DRY_GROUND
uniform sampler2D turf_diffuse : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D turf_nor_gl : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D turf_arm : repeat_enable, filter_linear_mipmap_anisotropic;

void riverbank(vec3 p,vec3 n,vec2 sweep,float detail,inout vec3 sand,inout vec3 normal,inout float ao,inout float rough){
	vec2 offset=p.xz-bank_footprint.xy;
	vec2 co=vec2(dot(offset,vec2(-lake_chart.y,lake_chart.x)),dot(offset,lake_chart.xy))*lake_chart.zw;
	float r=dot(co,co);
	float level=p.y-lake_centre.y;
	if(r<2.45 && level<17.){
		vec4 roots=grassland(p.xz);
		float green_zone=roots.r;
		float pocket=roots.g;
		float palm=roots.b;
		float imprint=roots.a;
		vec2 chart=p.xz*.074+.13*sweep;
		vec3 tufts;
		vec3 patina;
		vec2 grain;
		scan_plane(turf_diffuse,turf_arm,turf_nor_gl,chart,dFdx(chart),dFdy(chart),true,tufts,patina,grain);
		float grit=dot(tufts,vec3(.247,.671,.082));
		float scatter=smoothstep(.011,.106,grit)*.98;
		float blades=smoothstep(-.018,.028,tufts.g-tufts.r);
		float breakup=.27*(scatter-.48)+.22*(blades-.53)+.43*(detail-.46);
		float spread=1.-smoothstep(3.92,11.1,level+5.73*(.51-pocket)-4.18*palm+2.65*sweep.y);
		float verge=1.-smoothstep(1.37,2.273,r+.255*sweep.x+.065*(detail-.5));
		float exposed=smoothstep(.325,.758,n.y+.16*(pocket-.55));
		float inundated=verge*(1.-smoothstep(.07,2.43,level+.76*sweep.x+.19*breakup));
		float ferns=smoothstep(.018,.673,green_zone+.21*imprint+.18*palm+breakup+.48*(pocket-.55));
		float sward=verge*spread*ferns*(.287+.713*exposed)*smoothstep(-.44,1.08,level+.78*imprint+.68*breakup);
		float turf=max(sward,imprint*spread*.93);
		float stalk=smoothstep(.249,.816,.62*pocket+.32*green_zone+.21*blades+.25*palm+.075*imprint-.041*level+breakup);
		// Golden margins, cooler green in the shelter of the grove.
		vec3 summer=mix(vec3(.253,.254,.044),vec3(.023,.186,.033),stalk);
		vec3 emerald=mix(summer,vec3(.054,.327,.035),.4*blades+.24*imprint+.17*palm);
		vec3 humus=tufts*vec3(.248,.427,.279)+emerald*(.627+grit*3.1+.312*pocket+.31*(detail-.47));
		vec3 silt=mix(vec3(.206,.117,.05),vec3(.043,.074,.021),green_zone*.87);
		silt*=.737+grit*2.15+.31*scatter+.11*detail;
		sand=mix(sand,silt,inundated*.973);
		sand=mix(sand,humus,clamp(turf*.976,0.,1.));
		sand*=1.-.388*imprint;
		ao*=mix(1.,.51+.49*patina.r,.93*turf)*(1.-.37*imprint);
		rough=mix(rough,.39+.47*patina.g,turf);
		rough=mix(rough,.21+.16*patina.g,inundated*.84);
		normal=normalize(normal+vec3(grain.x,0.,grain.y)*(.487*turf+.198*inundated));
	}
}
#endif
