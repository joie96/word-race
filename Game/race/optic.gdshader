shader_type spatial;
// Moulded lamp with nested prismatic reflectors and an LED matrix. Filtering
// the cells in screen space keeps them from flickering on distant AI cars.
uniform float brake = 0.;
uniform vec3 spectrum : source_color = vec3(.21,.41,1.);
uniform int function_id = 0;
varying vec3 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	vec2 cell = point.xy*vec2(34.,39.);
	float fade = 1.-smoothstep(.36,1.3,length(fwidth(cell)));
	vec2 xy = fract(cell)-.5;
	float r = length(xy);
	float led = 1.-smoothstep(.065,.405,r);
	float steps = .5+.5*cos(r*39.);
	float facet = mix(.53,led*.9+steps*.21,fade);
	float f = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),1.81);
	float edge = 1.-smoothstep(.47,.95,f);
	vec3 dye = vec3(.47,.0026,.0014);
	vec3 bulb = mix(.38*spectrum+vec3(.46,.005,.003),vec3(1.,.006,.0028),brake);
	vec3 hot = mix(.68*spectrum+vec3(.61,.006,.003),vec3(2.6,.062,.012),brake);
	float intensity = .384+brake*3.62;
	if (function_id==1) {
		dye = vec3(.57,.74,.86);
		bulb = vec3(.55,.758,1.);
		hot = vec3(1.74,2.4,2.99);
		intensity = 1.37;
	} else if(function_id==2) {
		dye = vec3(.53,.13,.0);
		bulb = vec3(.96,.248,.01);
		hot = vec3(2.2,.961,.06);
		intensity = .37;
	}
	ALBEDO = dye*(.44+.44*facet);
	EMISSION = (bulb*.43+hot*facet*facet)*intensity*(1.-f*.76);
	EMISSION += f*f*dye*.21;
	EMISSION *= .63+.37*edge;
	METALLIC = .29;
	ROUGHNESS = .146;
	CLEARCOAT = .96;
	CLEARCOAT_ROUGHNESS = .103;
	SPECULAR = .71;
}
