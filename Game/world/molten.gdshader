shader_type spatial;
render_mode cull_disabled;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
uniform sampler2D strata : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bedding : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D fracture : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D embers : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D crust_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wind = 0.;
varying vec3 local_p;
varying vec3 local_n;
#include "wall_surface.gdshaderinc"
varying mat3 rock_basis;
varying flat int surface;
varying float phase;
#include "fountain.gdshaderinc"

void vertex() {
	surface = int(floor(UV.x));
	phase = wind + 2. * fract(dot(MODEL_MATRIX[3].xz, vec2(.37,.63)));
	local_p = VERTEX;
	local_n = NORMAL;
	rock_basis = MODELVIEW_NORMAL_MATRIX;
	ember_state=vec3(0.);
	if(surface>=81){
		float site=fract(dot(MODEL_MATRIX[3].xz,vec2(.37193,.61347)));
		VERTEX=lava_spout(VERTEX,UV2,surface,wind,site,ember_state);
		if(surface==81)local_p=VERTEX;
		else local_p=5.1*local_p+UV2.x*vec3(1.8,3.8,2.3);
	} else if (surface == 37) {
		float wave = -UV2.y * .64 - phase * 7.;
		VERTEX.z += .14 * sin(wave + UV2.x * 5.) + .085 * sin(wave * 1.65 + UV2.x * 22.);
		VERTEX.x += .093 * cos(wave * .61 + VERTEX.x);
	} else if (surface == 8) {
		VERTEX.y += .25 * cos(length(VERTEX.xz)*1.02 - phase*3.);
	}
}

vec4 layers(sampler2D source, vec3 point, vec3 weight) {
	return texture(source,point.zy)*weight.x+texture(source,point.xz)*weight.y+texture(source,point.xy)*weight.z;
}

#include "sightline.gdshaderinc"

void fragment() {
	if(blocks_car(VERTEX,CAMERA_POSITION_WORLD,FRAGCOORD.xy,false)) discard;
	vec3 p = local_p;
	vec3 normal = normalize(NORMAL)*(FRONT_FACING?1.:-1.);
	float fall = surface==37 ? 1. : 0.;
	if(surface>=81){
		vec3 light,shade;
		spatter_light(p,ember_state,surface,phase,shade,light);
		ALBEDO=shade;
		EMISSION=light;
		ROUGHNESS=.42;
		vec3 skin=cross(dFdy(VERTEX),dFdx(VERTEX));
		NORMAL=normalize(skin*sign(skin.z)+vec3(0.,0.,1.e-10));
	} else if (surface==37 || surface==8) {
		float t = phase;
		vec2 uv;
		float rim;
		if (surface==37) {
			float s = -UV2.y;
			float u = UV2.x;
			// Space out streaks as the sheet accelerates below the lip.
			uv=vec2(u*.55,(sqrt(16.+s)-4.)*.52 - t*.43);
			rim=smoothstep(.52,1.,abs(u));
		} else {
			float r=length(p.xz);
			uv=(p.xz + p.xz/max(.01,r)*sin(r*.7-t*1.35)*.24)*.064;
			uv+=vec2(.01,-.016)*t;
			rim=smoothstep(3.,11.,r);
		}
		vec4 swell = texture(fields,uv*vec2(1.48,.93)+vec2(-.02,.079)*t);
		uv+=(swell.rg-.5)*vec2(.11,.06);
		vec4 veins = texture(fracture,uv*vec2(1.04,.61)+swell.rg*.044);
		vec4 fragments = texture(fields,uv*vec2(3.9,1.58)+vec2(.047,-.134)*t);
		vec2 flow=uv*vec2(.72,.524)+.106*(fragments.gr-.5);
		float hot=sqrt(texture(embers,flow).r);
		vec2 slag=texture(crust_normal,flow).rg-.5;
		float temp=.097+.436*swell.r+.34*fragments.r+.189*veins.a+.29*veins.b-rim*.41-.094*(1.-fall)+.366*hot;
		float core=smoothstep(.46,1.05,temp);
		float crust=1.-smoothstep(.2,.52,temp);
		vec3 rock=vec3(.052,.022,.035)*(.38+veins.a);
		vec3 red=vec3(2.4,.039,.001);
		vec3 yellow=vec3(5.3,1.78,.063);
		ALBEDO=mix(vec3(.71,.053,.001),rock,crust);
		EMISSION=mix(red,yellow,core*core)*(1.-crust)+vec3(1.,.49,.082)*veins.b*(1.-.77*crust);
		ROUGHNESS=.257+.41*crust;
		NORMAL=normalize(normal+vec3((veins.rg-.5)*.167+slag*.487,0.));
	} else {
		// Broken columnar basalt. Project on all three axes and allow cooling
		// joints to run past a corner without stretching across the second face.
		vec3 n=normalize(local_n);
		vec3 w=pow(abs(n),vec3(3.2));
		w/=max(.001,dot(w,vec3(1.)));
		vec3 exposed=stone_space(fields,p);
		vec3 q=exposed*vec3(.039,.071,.047);
		q.y+=.084*q.z+.059*q.x;
		vec4 grit=layers(strata,q,w);
		vec4 fine=layers(strata,q*3.91,w);
		vec3 joint=exposed*vec3(.037,.048,.041)+.016*(grit.bgr-.5);
		joint.y+=.091*joint.x-.058*joint.z;
		vec4 xx=texture(bedding,joint.zy);
		vec4 yy=texture(bedding,joint.xz);
		vec4 zz=texture(bedding,joint.xy);
		vec4 split=xx*w.x+yy*w.y+zz*w.z;
		vec3 slope=vec3(0.,xx.yx-.5)*w.x+vec3(yy.x-.5,0.,yy.y-.5)*w.y+vec3(zz.xy-.5,0.)*w.z;
		slope=(slope-n*dot(n,slope))*2.2;
		vec3 stone;
		vec3 gradient;
		wall_surface(exposed,n,w,length(VERTEX),gradient,stone);
		slope=slope*.61+gradient;
		vec3 ridge=normalize(n+slope);
		float layer=clamp(.17+.49*grit.b+.46*fine.b+.193*split.b,0.,1.);
		float crevice=smoothstep(.04,.88,split.a)*(.33+.67*grit.a);
		float crystal=smoothstep(.3,.86,split.b*.63+.52*grit.b);
		float wet=1.-smoothstep(.41,8.,p.y);
		float flow=abs(p.x)*.71 + abs(p.z+p.y*.239)*.53;
		float edge=1.-smoothstep(3.41,16.3,flow);
		float inward=clamp(.47+dot(ridge,normalize(vec3(-p.x,.01,-p.z-.19*p.y)))*.56,0.,1.);
		float heat=edge*edge*(.86+.12*sin(phase*3.+p.y*.9+p.x))*(.36+1.6*inward)+.23*wet;
		vec3 cool=surface==14?vec3(.253,.19,.167):vec3(.135,.128,.16);
		ALBEDO=mix(vec3(.026,.02,.031),cool,crystal)*(.47+.79*layer)*(.19+.87*crevice)*stone.z;
		float fissure=(1.-crevice)*smoothstep(.44,.9,grit.a);
		EMISSION=vec3(1.,.165,.019)*heat*(.116+.79*layer+.31*crystal+.7*fissure)*stone.z
				+vec3(.017,.024,.044)*max(0.,.54+ridge.y)*crevice;
		NORMAL=normalize(normal+rock_basis*slope*(FRONT_FACING?1.:-1.)+vec3(.407*(fine.rg-.5),0.));
		ROUGHNESS=.26+.32*grit.b+.31*stone.y-.16*wet;
		AO=(.27+.73*crevice)*(.47+.53*stone.x);
	}
}
