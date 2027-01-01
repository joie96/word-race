// The same strata continue from the heightfield onto boulders and portals.
// Tile parameters contain frequency, exposure, slope gain and local contrast.
uniform vec4 face_tile = vec4(0.);
uniform sampler2D face_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D face_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D face_arm : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 soil_tile = vec4(0.);
uniform sampler2D soil_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_arm : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;

// Project the two slopes of a GL tangent-space normal into the world plane
// used for that sample. Remove the component along the smooth surface normal
// at the end so that vertical overhangs keep the correct lighting.
void weathering(vec3 p, vec3 n, vec3 macro, vec3 w, vec4 site, float shelf, float depth,
				inout vec3 base, inout vec3 normal, inout float ao, inout float rough){
	if(face_tile.x==0.)return;
	float settling=smoothstep(.35,.91,n.y+.146*(macro.b-.5)+.113*(shelf-.5));
	if(GEOLOGY==9 || GEOLOGY==13)settling=.68*settling+.32*shelf;
	vec3 blend=w*w;
	blend/=max(dot(blend,vec3(1.)),.001);
	vec3 wall=p*face_tile.x;
	wall.y=-wall.y-.072*wall.x+.121*wall.z;
	vec2 top=p.xz*soil_tile.x;
	if(toured_surface){
		// Expose the bed beneath rubble and on the upper parts of cliffs.
		settling*=1.-.62*smoothstep(.21,.89,site.b+.25*(macro.r-.5)-.46*site.r);
	}
	float cap=blend.y*settling;
	vec3 bed;
	vec3 patina;
	vec3 gradient;
	vec3 stone_weight=blend;
	stone_weight.y-=cap;
	scan_stone(face_albedo,face_arm,face_normal,wall,stone_weight,bed,patina,gradient);
	gradient*=face_tile.z;
	vec3 grain=(bed*face_tile.y-vec3(1.-cap))*face_tile.w;
	vec2 dx=dFdx(top);
	vec2 dy=dFdy(top);
	if(cap>.001){
		vec3 sand;
		vec3 sand_arm;
		vec2 ds;
		scan_plane(soil_albedo,soil_arm,soil_normal,top,dx,dy,false,sand,sand_arm,ds);
		grain+=(sand*soil_tile.y-1.)*cap*soil_tile.w;
		patina+=sand_arm*cap;
		gradient.xz+=vec2(ds.x,-ds.y)*soil_tile.z*cap;
	}
	gradient-=n*dot(gradient,n);
	float far_side=smoothstep(56.,230.,depth);
	if(GEOLOGY==8){
		// Sun-polished faces bordering the dune fields. Fine facets
		// remain in the pale stone while only the darker faults open up.
		float sheltered=smoothstep(.32,.54,macro.r+.27*(macro.g-.5)+.28*(site.b-.29));
		float exposed=mix(.564,1.,sheltered);
		grain*=mix(exposed,1.,cap);
		patina.r=mix(1.,patina.r,mix(.32+.68*exposed,1.,cap));
		gradient*=mix(.53+.47*exposed,1.,cap);
	}
	float lum=dot(grain,vec3(.2126,.7152,.0722));
	// Group the fine scan into painted midtones. Keep the hue of the
	// original setting, even in snow, shaded rock or red volcanic ash.
	float pools=smoothstep(-.69,.06,lum)*.48+.38*smoothstep(.15,.83,lum)-.445;
	vec3 tint=vec3(.426*lum+.83*pools)+.097*(grain-lum);
	// Preserve the painted large-scale colour and baked shadow in the
	// fissures. Roll off highlights on quartz and pale sand.
	vec3 density=clamp(1.+tint*(.93-.54*far_side),vec3(.49),vec3(1.49));
	float crevice=mix(.39,1.,patina.r);
	base*=density*(.61+.39*crevice);
	ao*=crevice;
	rough=clamp(rough*.59+.41*patina.g,.27,.96);
	normal=normalize(mix(n,normal,.61)+gradient*(.77-.46*far_side));
}
