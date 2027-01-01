shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix;
uniform float wind = 0.;
uniform bool titan = false;
uniform bool warning = false;
uniform bool dragon = false;
uniform bool beam = false;
varying flat int slot;
varying vec3 local;
varying vec3 normal_local;

void vertex() {
	slot = int(floor(UV.x));
	if(dragon) {
		float along = -VERTEX.z;
		float wave = wind*2.7-.16*along;
		float reach = smoothstep(7.,54.,along);
		VERTEX.x += .31*sin(wind*1.3)+1.08*reach*sin(wave);
		VERTEX.y += .48*cos(wind*1.21) + 1.71*reach*cos(wave);
	}
	local = VERTEX;
	normal_local = NORMAL;
}

void fragment() {
	vec3 n = normalize(normal_local);
	float angle = clamp(dot(VIEW,normalize(NORMAL)),0.,1.);
	float grazing = pow(1.-angle,2.);
	float soft = dot(n,normalize(vec3(-.26,.56,.81)));
	float light = .058+.91*smoothstep(-.03,.96,soft);
	bool face_projection = !(titan || warning || dragon || beam);
	float density = warning?1.88:(face_projection?1.41:1.04);
	float line = local.y*density - (face_projection?.13:.032)*local.z + wind*.58;
	float width = max(.01,fwidth(line));
	// Integrate unresolved stripes at distance and near grazing angles.
	float strip = 1.-smoothstep(.215-.54*width,.215+.54*width,abs(fract(line)-.5));
	strip = mix(strip,.43,smoothstep(.22,.96,width));
	float sweep = fract(local.y*.022-wind*.16);
	float refresh = 1.+.38*pow(max(0.,1.-abs(sweep-.5)*8.),3.);
	vec3 deep = vec3(.0009,.004,.046)+vec3(.0,.015,.092)*light;
	vec3 ray = mix(vec3(.012,.082,.78),vec3(.005,1.68,2.63),light*(.64+.36*light));
	ALBEDO = deep + ray*(strip*refresh) + vec3(.021,.085,.48)*grazing;
	// Resolve the recessed lids independently of the scanlines. The eye
	// follows the circular profile of the head, not the camera.
	vec3 head = titan ? (local-vec3(.0,45.,.0))/.661 : local;
	float dx=abs(head.x)-4.21;
	float face=smoothstep(4.,7.1,head.z);
	float brow=head.y-(1.64+.16*dx-.084*dx*dx);
	float lid=head.y-(.31+.092*dx-.069*dx*dx);
	float socket=1.-smoothstep(.76,1.66,length(vec2(dx*.48,lid*1.03)));
	float iris=length(vec2(dx,lid));
	float opening=1.-smoothstep(.53,.87,length(vec2(dx*.56,lid*1.54)));
	float gaze=(.21+.74*(1.-smoothstep(.29,.64,iris)))*opening;
	float crease=(1.-smoothstep(.03,.41,abs(brow)))*(1.-smoothstep(.68,2.7,abs(dx)));
	float expression=.54*socket+.41*crease;
	if(face_projection) {
		// Blue-green scan phosphor. Distortion tracks the nose and cheek
		// profile so the projected lines turn around the facial features.
		vec3 phosphor=mix(vec3(.002,.047,.61),vec3(.002,1.173,1.57),light);
		float contour=pow(max(0.,1.-angle),1.1);
		float intensity=(.88+.12*cos(head.x*.76+wind*.71))*refresh;
		ALBEDO=vec3(.004,.006,.057)+phosphor*(.056+strip*.95*intensity)+vec3(.027,.051,.241)*contour;
		float brow_span=1.-smoothstep(1.88,3.8,abs(dx));
		expression=max(expression,.81*(1.-smoothstep(.17,.89,abs(brow)))*brow_span);
		expression+=.41*(1.-smoothstep(.08,.49,abs(lid-.32)))*(1.-smoothstep(.37,2.1,abs(dx)));
		expression+=.82*(1.-smoothstep(.13,.74,length(vec2(abs(head.x)-1.04,(head.y+5.33)*1.51))));
		expression+=.32*(1.-smoothstep(.19,.62,abs(abs(head.x)-1.34)))*(1.-smoothstep(1.71,4.76,abs(head.y+2.21)));
		gaze*=1.53;
	}
	float mouth=head.y+9.58+.039*head.x*head.x-.19*exp(-pow(abs((abs(head.x)-.96)/.68),2.));
	expression+=.66*(1.-smoothstep(.11,.37,abs(mouth)))*(1.-smoothstep(2.4,3.8,abs(head.x)));
	ALBEDO=(1.-face*min(expression,.95))*ALBEDO+face*gaze*vec3(.37,1.38,1.97);
	// Never obstruct the player's car even when they take the lower jump.
	float visibility = smoothstep(13.,33.,length(VERTEX));
	ALPHA = (.59+.34*strip+.06*angle)*visibility;
	if(warning){
		visibility=smoothstep(3.,11.,length(VERTEX));
		vec3 cyan=mix(vec3(.002,.133,.45),vec3(.009,1.52,2.28),.25+.75*light);
		vec3 neon=mix(cyan,vec3(2.72,.019,1.4),slot==7?1.:0.);
		ALBEDO=neon*(.29+strip*.91*refresh+.4*grazing);
		ALPHA=(.4+.469*strip+.08*angle)*visibility;
	}
	if(dragon){
		vec3 tint=slot==7?vec3(1.33,.012,1.18):vec3(.003,1.37,2.11);
		float shine=.29+.72*light+.76*grazing;
		float ripple=.62+.28*pow(max(0.,cos(local.z*.71+wind*3.1)),5.);
		ALBEDO=tint*(.041+1.91*strip*refresh)*shine*ripple;
		if(slot==9) ALBEDO=vec3(.46,2.63,3.54);
		ALPHA=(.39+.51*strip+.073*angle)*smoothstep(4.,14.,length(VERTEX));
	}
	if(beam){
		float x=abs(local.x);
		float blink=.75+.21*cos(.84*x+3.46*wind);
		float transfer=pow(max(0.,cos(x*.63+wind*5.)),8.);
		ALBEDO=vec3(.019,1.12,1.67)*blink+vec3(.14,.68,.82)*transfer;
		ALPHA=(slot==35?.089:(slot==9?.99:.67))*smoothstep(6.,17.,length(VERTEX));
	}
}
