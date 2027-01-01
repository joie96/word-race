shader_type spatial;
uniform bool asphalt = false;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
uniform int sector = 0;
uniform bool basin = false;
uniform vec4 tint : source_color = vec4(1.0);
varying vec3 position_m;

void vertex() {
	position_m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 cell) {
	vec3 seed = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	seed += dot(seed, seed.yzx + 33.33);
	return fract((seed.x + seed.y) * seed.z);
}

float noise2(vec2 pos) {
	vec2 cell = floor(pos);
	vec2 weight = smoothstep(vec2(0.0), vec2(1.0), fract(pos));
	return mix(mix(hash(cell), hash(cell + vec2(1, 0)), weight.x),
		mix(hash(cell + vec2(0, 1)), hash(cell + vec2(1)), weight.x), weight.y);
}

void fragment() {
	if (asphalt) {
		vec2 road = UV * vec2(21.8, 16.0);
		float edge = min(road.x, 21.8 - road.x);
		float grain = mix(noise2(road * 33.0), 0.5, smoothstep(0.02, 0.15, length(fwidth(road))));
		float variation = noise2(road * vec2(1.8, 0.31));
		float wear = smoothstep(0.55, 0.95, cos((edge - 0.7) * 2.85));
		float feather = max(0.014, fwidth(edge));
		float strip = smoothstep(3.15, 3.15 + feather, edge) - smoothstep(4.35, 4.35 + feather, edge);
		float phase = road.y - edge * 0.52;
		float diagonal = abs(fract(phase / 10.9) - 0.5) * 10.9;
		float arrow = (1.0 - smoothstep(1.65, 1.65 + fwidth(phase), diagonal)) * smoothstep(4.35, 4.35 + feather, edge);
		float line = road.y + clamp(edge - 5.4, 0.0, 2.35);
		float gap = min(abs(fract(line / 10.9) - 0.5) * 10.9, abs(edge - 2.44));
		float footprint = max(0.001, fwidth(gap));
		float seam = (1.0 - smoothstep(0.008, 0.022 + footprint, gap)) * min(1.0, 0.035 / footprint);
		float panel = hash(vec2(floor(line / 10.9 + 0.5), 0.0));
		vec3 base = mix(vec3(0.032, 0.04, 0.062), vec3(0.17, 0.19, 0.23), smoothstep(2.42, 2.44 + feather, edge)) * (0.94 + 0.12 * panel);
		base = mix(base, vec3(0.025, 0.11, 0.16), strip);
		float boost = max(step(575.0, road.y) - step(603.0, road.y), step(2200.0, road.y) - step(2228.0, road.y));
		float grid = max(1.0 - smoothstep(105.0, 110.0, road.y), smoothstep(3060.0, 3070.0, road.y));
		float spine = smoothstep(10.25, 10.25 + feather, edge) - smoothstep(10.78, 10.78 + feather, edge);
		base = mix(base, vec3(0.53, 0.59, 0.64), spine * (1.0 - grid));
		base = mix(base, vec3(0.018, 0.19, 0.25), arrow * grid * 0.85);
		EMISSION = (vec3(0.008, 0.055, 0.65) + vec3(0.16, 0.42, 1.6) * arrow) * boost;
		float border = exp(-edge * 1.6);
		AO = 1.0 - border * 0.58;
		AO_LIGHT_AFFECT = 0.8;
		ALBEDO = base * (0.96 + grain * 0.055 + variation * 0.06 - wear * 0.028) * (1.0 - seam * 0.48);
		ROUGHNESS = 0.36 - wear * 0.035 + variation * 0.06 + grain * 0.025 + seam * 0.2;
		CLEARCOAT = 0.25;
		CLEARCOAT_ROUGHNESS = 0.44;
		float relief = grain * 0.00028 - seam * 0.004;
		vec3 across = cross(dFdy(VERTEX), NORMAL);
		vec3 along = cross(NORMAL, dFdx(VERTEX));
		float area = dot(dFdx(VERTEX), across);
		NORMAL = normalize(NORMAL - sign(area) * (across * dFdx(relief) + along * dFdy(relief)) / max(abs(area), 0.000001));
	} else {
		vec3 world_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		// Blend projections at vertical cliffs. Elevation rather than triangle
		// UVs drives the sandstone bands so the strata wrap around the pillars.
		vec3 weight=pow(abs(world_normal),vec3(4.));
		weight/=max(.001,dot(weight,vec3(1.)));
		vec3 uvw=position_m*vec3(.014,.019,.014);
		vec3 grain=weight.x*texture(fields,uvw.zy).rgb
			+weight.y*texture(fields,uvw.xz).rgb+weight.z*texture(fields,uvw.xy).rgb;
		vec3 detail=weight.x*texture(fields,uvw.zy*5.4).rgb
			+weight.y*texture(fields,uvw.xz*5.4).rgb+weight.z*texture(fields,uvw.xy*5.4).rgb;
		float sediment=position_m.y*.188+position_m.x*.013+grain.r*.56+grain.g*.118;
		float band=texture(fields,vec2(.33,sediment*.085)).g;
		float ridge=abs(sin(sediment*2.18+grain.g*.27+detail.g*.13));
		float seam=(1.-smoothstep(.0,.13+fwidth(ridge),ridge))*(1.-weight.y);
		float scree=smoothstep(.35,.8,grain.r*.53+grain.b*.23+detail.r*.24);
		float height=grain.r*.34+grain.g*.33+detail.g*.26+detail.b*.07;
		float pit=pow(clamp(1.-grain.g*.76-detail.r*.46,0.,1.),2.);
		vec3 rock=mix(tint.rgb,vec3(.164,.084,.067),.36);
		rock*=mix(vec3(.58,.42,.49),vec3(1.31,1.02,.76),band*.54+height*.46);
		if(sector==2) {
			rock=mix(tint.rgb,vec3(.141,.116,.16),.52)*(.61+height*.575);
			rock+=vec3(.093,.066,.048)*scree;
			seam=0.;
		} else if(basin) {
			vec3 dry=texture(fields,position_m.xz*.0023).rgb;
			float wash=abs(dry.r-.36+grain.r*.11);
			rock=mix(vec3(.085,.044,.035),vec3(.31,.144,.069),smoothstep(.01,.13,wash));
			rock*=.58+dry.g*.44+grain.g*.31;
		} else {
			rock=mix(rock,rock*vec3(1.56,1.47,1.28),scree*max(.24,world_normal.y));
		}
		ALBEDO=rock*(.42+.85*height+.14*detail.b-.26*seam-.36*pit);
		ROUGHNESS=.96-.17*height;
		AO=clamp(.65+.39*height-.31*pit-.32*seam,.1,1.);
		AO_LIGHT_AFFECT=.52;
		float relief=.25*grain.r+.135*grain.g+.056*detail.r+.031*detail.g-.056*seam-.085*pit;
		vec3 a=cross(dFdy(VERTEX),NORMAL);
		vec3 b=cross(NORMAL,dFdx(VERTEX));
		float size=dot(dFdx(VERTEX),a);
		NORMAL=normalize(NORMAL-sign(size)*(a*dFdx(relief)+b*dFdy(relief))/max(abs(size),.00001));
	}
	SPECULAR = asphalt ? 0.46 : 0.22;
}
