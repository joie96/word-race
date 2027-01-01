shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D scales: source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief: hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D material_map: filter_linear_mipmap;
uniform float time_s;
uniform float gape : hint_range(0.0,1.0);
uniform float strike : hint_range(0.0,1.0);
uniform vec3 reach;
uniform float pitch_angle;
uniform float look_angle;
varying vec3 rest;

mat2 bend(float theta){
	float s=sin(theta), c=cos(theta);
	return mat2(vec2(c,s),vec2(-s,c));
}

void vertex(){
	rest=VERTEX;
	vec3 p=VERTEX;
	// Both heel joints are locked to the bank. Body motion is distributed
	// along the spine. Coordinates are in the source animal's local metres.
	float chest=smoothstep(1.38,3.8,p.y)*smoothstep(-2.2,1.8,p.z);
	float arm=smoothstep(1.8,2.4,p.z);
	float skull=smoothstep(2.42,3.77,p.z);
	float tail=1.0-smoothstep(-5.95,-.35,p.z);
	float breath=sin(time_s*1.52+p.z*.29);
	float teeth=smoothstep(.62,.7,UV2.y);
	p.x-=teeth*(1.-smoothstep(.0,.36,gape))*(p.x-.044)*.21;
	float jaw=UV2.x*smoothstep(4.09,4.57,p.z)*(.055+.023*breath+gape*.875);
	mat2 hinge=bend(jaw);
	vec2 joint=vec2(4.29,4.09);
	p.yz=hinge*(p.yz-joint)+joint;
	// A small recoil leads the bite. The upper jaw also lifts before
	// the lunge and the snout tracks the road instead of rotating in place.
	float tilt=(pitch_angle+.023*breath*(1.-strike))*skull;
	mat2 pitch=bend(tilt);
	vec2 pivot=vec2(4.03,3.05);
	p.yz=pitch*(p.yz-pivot)+pivot;
	p.y+=mix(chest,1.,arm)*.063*breath*(1.-strike);
	p.x+=.027*breath*chest*sign(p.x)*(1.-strike);
	float yaw=tail*(.157*sin(.94*time_s+p.z*.28)+.11*strike);
	float turn=(.026*sin(.83*time_s)*(1.-strike)+look_angle)*skull;
	mat2 pan=bend(yaw+turn);
	vec2 swivel=vec2(.044,mix(-.27,3.17,skull));
	p.xz=pan*(p.xz-swivel)+swivel;
	p.y+=tail*(.19*sin(.85*time_s+p.z*.44)-.32*strike);
	// Keep the toes planted. Let the hips lead the ribcage, shoulders
	// and finally the vertebrae of the neck. The skull stays rigid.
	float legs=smoothstep(.35,2.93,rest.y);
	float hips=legs*smoothstep(-3.87,-.24,rest.z);
	float thorax=max(smoothstep(-.55,2.81,rest.z)*legs,arm);
	float push=hips*.41+thorax*.34+skull*.25;
	float lean=thorax*.34+skull*.66;
	p+=reach*vec3(lean,lean,push);
	p.y-=.145*strike*hips*(1.-skull);
	VERTEX=p;
	mat2 rotation=bend(jaw+tilt);
	NORMAL.yz=rotation*NORMAL.yz;
	NORMAL.xz=pan*NORMAL.xz;
	TANGENT.yz=rotation*TANGENT.yz;
	TANGENT.xz=pan*TANGENT.xz;
	BINORMAL.yz=rotation*BINORMAL.yz;
	BINORMAL.xz=pan*BINORMAL.xz;
}

void fragment(){
	if(!FRONT_FACING){ NORMAL=-NORMAL; BINORMAL=-BINORMAL; }
	NORMAL_MAP=vec3(.5,.5,1.);
	if(UV2.y<.122){
		vec3 colour=texture(scales,UV).rgb;
		float rough=texture(material_map,UV).g;
		float ground=smoothstep(.03,1.54,rest.y);
		float shine=smoothstep(.43,.64,colour.r);
		ALBEDO=colour*vec3(1.15,1.12,1.065)*mix(.54,1.,ground);
		ROUGHNESS=clamp(rough*.66+.18,.42,.89);
		NORMAL_MAP=texture(relief,UV).xyz;
		NORMAL_MAP_DEPTH=.73;
		SPECULAR=.32;
		// Iridescent reflection limited to the small amber eye.
		vec3 eye=vec3(abs(rest.x-.044),rest.y,rest.z);
		float iris=(1.-smoothstep(.032,.086,length(eye.yz-vec2(4.731,4.862))))*shine;
		EMISSION=vec3(.87,.41,.035)*iris;
	} else if(UV2.y<.63){
		float depth=smoothstep(3.97,5.51,rest.z);
		vec3 gum=mix(vec3(.067,.009,.017),vec3(.36,.043,.058),depth);
		float cavity=smoothstep(.12,.98,depth);
		if(UV2.y>.553){
			float rim=smoothstep(.13,.56,UV.y)*(1.-smoothstep(.61,.97,UV.y));
			gum=mix(vec3(.047,.012,.008),vec3(.20,.031,.026),rim);
			gum*=.91+.091*sin(rest.z*64.+abs(rest.x)*23.);
		} else if(UV2.y>.435) {
			float line=abs(UV.y-.5);
			float ridge=sin(214.*UV.x+14.*line)*sin(171.*UV.y-UV.x*23.);
			gum=mix(gum,vec3(.40,.062,.058),.45+.032*ridge);
			gum*=.68+.32*smoothstep(.001,.12,line);
		} else {
			gum*=.62+.1*sin(83.*rest.z+UV.x*25.);
		}
		ALBEDO=gum*(.31+.69*cavity);
		ROUGHNESS=.33+.17*(1.-cavity);
		SPECULAR=.39;
		EMISSION=gum*.021;
	} else {
		ALBEDO=mix(vec3(.104,.041,.016),vec3(.94,.77,.52),smoothstep(.17,.79,UV.x));
		ROUGHNESS=.36;
		SPECULAR=.37;
	}
}
