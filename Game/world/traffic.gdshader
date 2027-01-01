shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D wear : repeat_enable, filter_linear_mipmap;
uniform float time;
varying vec3 model_p;
varying float seed;

void vertex(){
	model_p = VERTEX;
	seed = fract(dot(MODEL_MATRIX[3].xz, vec2(.361,.713)));
}

void fragment(){
	int tag = int(floor(UV.x));
	vec3 p = model_p;
	vec2 coord = vec2(p.x+p.z*.88,p.y-p.z*.35);
	vec4 dust = texture(wear,coord*.24+seed);
	float scratches = smoothstep(.5,.91,dust.b);
	float retro = pow(max(.0,dot(VIEW,NORMAL)),4.);
	float rough = .40;
	float metal = .06;
	vec3 color = vec3(.016,.017,.024);
	vec3 glow = vec3(0.);
	if(tag==1){
		color = vec3(.97,.077,.003);
		glow = color*.17;
		rough = .27;
	} else if (tag==2){
		color = vec3(.98,.65,.002);
		rough = .28;
		glow = color*(.42+.41*retro);
	} else if(tag==3){
		color = vec3(.92,.94,.98);
		rough = .32;
		glow = color*(.24+.45*retro);
	} else if(tag==4){
		color = vec3(1.,.51,.023);
		rough = .18;
		glow = color*(1.68+1.23*sin(time*7.+seed*6.));
	} else if(tag==5){
		color = vec3(.057,.062,.088);
		rough = .35;
		metal = .44;
	} else if(tag==6){
		color = vec3(.96,.84,.39);
		metal = .81;
	} else if(tag==7){
		color = vec3(.008,.010,.017);
		rough = .19;
		float dots = sin(p.y*115.)*cos(p.x*97.)*.5+.5;
		float mask = 1.-smoothstep(.004,.033,fwidth(p.y));
		float offset = abs(p.y-1.30)*1.12;
		float chevrons = abs(fract((p.x+sign(p.x)*offset)/.684)-.5);
		float strobe = .62+.31*sin(time*6.8+abs(p.x)*3.4);
		float signal = (1.-smoothstep(.102,.181,chevrons))*(1.-smoothstep(.212,.28,abs(p.y-1.3)));
		glow = vec3(1.81,.53,.006)*mix(.77,.44+.84*dots,mask)*signal*strobe;
		color += vec3(.56,.23,.002)*signal;
	} else if(tag==8){
		metal = .77;
		color = vec3(.38,.4,.45);
		rough = .26;
	}
	float base = smoothstep(-.075,.59,p.y);
	ALBEDO = color*(.79+.31*dust.r)*(1.-.33*scratches)*(.48+.52*base);
	ROUGHNESS = clamp(rough+.24*scratches+.12*(dust.g-.5),.09,1.);
	METALLIC = metal;
	EMISSION = glow*(.81+.22*dust.r)*(1.-.33*scratches);
}
