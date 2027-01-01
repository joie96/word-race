shader_type spatial;
render_mode cull_disabled;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
uniform sampler2D strata : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bedding : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D fracture : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D embers : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D crust_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
#include "wall_surface.gdshaderinc"
varying mat3 rock_basis;
uniform float wind = 0.;

varying vec3 point;
varying vec3 local_n;
varying flat int slot;

void vertex() {
	slot = int(floor(UV.x));
	if (slot == 37) {
		VERTEX.y += .31*sin(wind*1.03+VERTEX.z*.13)+.18*cos(VERTEX.x*.32+VERTEX.z*.52+wind*.65);
	}
	point = VERTEX;
	local_n = NORMAL;
	rock_basis = MODELVIEW_NORMAL_MATRIX;
}

vec4 striation(vec3 p,vec3 w) {
	return texture(strata,p.zy)*w.x + texture(strata,p.xz)*w.y + texture(strata,p.xy)*w.z;
}

#include "sightline.gdshaderinc"

void fragment() {
	if(blocks_car(VERTEX,CAMERA_POSITION_WORLD,FRAGCOORD.xy,false)) discard;
	vec3 p = point;
	vec3 normal = normalize(NORMAL)*(FRONT_FACING?1.:-1.);
	if (slot == 37) {
		vec2 uv = p.xz*vec2(.042,.021);
		uv.y += wind*.06;
		vec4 noise = texture(fields,uv*.63+vec2(-.031,0.)*wind);
		uv += .15*(noise.rg-.5);
		vec4 cracks = texture(fracture,uv);
		vec4 smoke = texture(fields,uv*vec2(2.4,2.1)-wind*.018);
		float hot = sqrt(texture(embers,uv*.746).r);
		vec2 slag = texture(crust_normal,uv*.746).rg-.5;
		float heat = .401*noise.r + .389*smoke.g + .31*cracks.b + .182*cracks.a + .268*hot;
		float glow = smoothstep(.54,.91,heat);
		float shell = 1.-smoothstep(.31,.59,heat);
		ALBEDO = mix(vec3(.57,.042,.006),vec3(.039,.016,.029)*(.5+noise.b),shell);
		EMISSION = (1.-.94*shell)*mix(vec3(2.1,.055,.001),vec3(5.1,1.67,.019),glow*glow);
		NORMAL = normalize(normal + vec3(.24*(cracks.rg-.5)+.52*slag,0.));
		ROUGHNESS = .25+.48*shell;
	} else {
		vec3 n = normalize(local_n);
		vec3 w = pow(abs(n),vec3(4.));
		w /= max(.0001,dot(w,vec3(1.)));
		vec3 exposed=stone_space(fields,p);
		vec3 coord = exposed*vec3(.052,.074,.061);
		coord.y += .116*coord.x + .085*coord.z;
		vec4 coarse = striation(coord,w);
		vec4 fine = striation(coord*3.89,w);
		float crevice = smoothstep(.067,.81,coarse.a)*(.73+.27*fine.a);
		float band = .31+.92*coarse.b+.41*fine.b;
		float floor_y = slot == 14 ? -7. : 3.;
		float bottom = 1.-smoothstep(floor_y-31.,floor_y+26.,p.y);
		float cliff = .35+.65*max(dot(n,normalize(vec3(.27,.83,.39))),0.);
		vec3 glow;
		vec3 color;
		vec3 relief=vec3(0.);
		if (slot==20) {
			float d=length(vec2(p.x+4.,p.z));
			float fire=1.-smoothstep(7.,64.,d);
			float pulse=.86+.072*cos(wind*4.3+p.x*.18+p.z*.21)+.053*sin(p.z*.064-wind);
			float opening=smoothstep(56.,84.,abs(p.z))+smoothstep(111.,170.,p.x);
			vec3 bank=mix(vec3(.091,.077,.068),vec3(.31,.203,.131),smoothstep(.41,.78,coarse.a));
			color=mix(bank,vec3(.091,.077,.097),clamp(opening,.0,1.));
			glow=vec3(.051,.078,.115)*(.52+.39*opening)+vec3(1.,.181,.013)*fire*fire*pulse;
		} else if (slot==14) {
			// Follow the local surface with rough, partly wet plates of obsidian.
			vec3 ph = exposed*vec3(.015,.021,.015)+.009*(coarse.bga-.5);
			ph.y+=.083*ph.z+.114*ph.x;
			vec4 fx=texture(bedding,ph.zy);
			vec4 fy=texture(bedding,ph.xz);
			vec4 fz=texture(bedding,ph.xy);
			vec4 bed=fx*w.x+fy*w.y+fz*w.z;
			vec3 grad=vec3(0.,fx.yx-.5)*w.x+vec3(fy.x-.5,0.,fy.y-.5)*w.y+vec3(fz.xy-.5,0.)*w.z;
			grad=(grad-n*dot(n,grad))*2.4;
			vec3 wall=normalize(n+grad);
			relief=rock_basis*grad*sign(dot(rock_basis*n,normal));
			cliff=.15+.85*max(dot(wall,normalize(vec3(.12,.85,.39))),.0);
			crevice*=.103+.897*smoothstep(.19,.975,bed.a);
			band*=.115+1.36*bed.b*bed.b+.264*bed.b;
			float side = abs(p.x);
			vec3 delta = vec3(side-13.,p.y-11.,p.z+291.);
			delta.z *= .39;
			float light = 1.-smoothstep(8.,45.,length(delta));
			float flood = .094+.906*max(0.,dot(wall*vec3(sign(p.x),1.,1.),normalize(-delta)));
			float door = 1.-smoothstep(13.,52.,length(vec3(side,p.y+6.,p.z+377.)));
			color = mix(vec3(.031,.024,.036),vec3(.119,.124,.144),bed.b)*(.64+.37*coarse.a)*crevice;
			glow = vec3(.031,.153,.47)*light*flood + vec3(.017,.039,.096)*(.19+door);
			glow*=.31+.91*smoothstep(.11,.77,bed.b+.18*fine.a);
			vec3 wet=vec3(.029,.049,.112)*pow(max(dot(wall,normalize(vec3(.33,.51,.73))),.0),7.);
			glow+=wet*(.21+bed.a);
		} else {
			float light = 1.-smoothstep(3.,73.,length(vec3(p.x*.88,p.y,(p.z+170.)*.39)));
			float pulse = .9+.081*cos(wind*3.3+p.x*.18+p.z*.21)+.074*sin(p.z*.064-wind);
			vec3 ph=exposed*vec3(.012,.019,.012);
			ph.y+=.162*ph.x-.094*ph.z;
			vec4 bed=texture(bedding,ph.zy)*w.x + texture(bedding,ph.xz)*w.y + texture(bedding,ph.xy)*w.z;
			crevice*=.16+.84*smoothstep(.16,.96,bed.a);
			band*=.283+.76*bed.b+.51*bed.b*bed.b;
			color = vec3(.169,.071,.058)*(.41+.78*bed.b)*crevice;
			glow = vec3(.86,.093,.003)*(light*light*pulse*(.33+bottom*.96)+.041);
		}
		vec3 gradient;
		vec3 stone;
		wall_surface(exposed,n,w,length(VERTEX),gradient,stone);
		color*=stone.z;
		glow*=stone.z*(.61+.39*stone.x);
		relief+=rock_basis*gradient*sign(dot(rock_basis*n,normal));
		vec2 bump = (coarse.rg-.5)*.38 + (fine.rg-.5)*.269;
		ALBEDO = color*band*(.71+.29*cliff);
		EMISSION = glow*band*crevice;
		NORMAL = normalize(normal+relief+vec3(bump,0.));
		ROUGHNESS = (slot==14?.238:.37)+.173*fine.b+.292*stone.y;
		AO = (.22+.78*crevice)*(.47+.53*stone.x);
	}
}
