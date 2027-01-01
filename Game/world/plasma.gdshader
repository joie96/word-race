shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
uniform float wind = 0.;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;

// Jet coordinates are built into the two independent nozzle sleeves. Scroll
// the plasma downstream and let the large blue sheath trail the white core.
varying float phase;
void vertex(){
	phase = dot(floor((MODEL_MATRIX * vec4(VERTEX,1.)).xz/31.),vec2(1.34,.717));
	VERTEX.y += .46*sin(wind*1.6);
}

#include "sightline.gdshaderinc"

void fragment(){
	if(blocks_car(VERTEX,CAMERA_POSITION_WORLD,FRAGCOORD.xy,false)) discard;
	float t = clamp(UV.y,0.,1.);
	float a = fract(UV.x);
	float sheath = step(1.5,UV.x);
	float rate = .44+.066*sheath;
	float scroll = t*.91-wind*rate;
	vec4 gr = texture(fields,vec2(a,scroll+.049*phase));
	float f = pow(abs(dot(VIEW,normalize(NORMAL))),.55);
	float falloff = (1.-smoothstep(.21,.98,t+.131*(gr.r-.45)));
	float disk = exp(-12.*t);
	float shock = .38+.62*pow(.5+.5*cos(t*37.-wind*4.76+.63*gr.r),4.);
	vec3 violet = mix(vec3(.374,.041,1.67),vec3(.017,.37,2.4),sheath);
	vec3 gas = mix(violet,vec3(.82,2.23,4.2),exp(-t*5.87));
	gas += vec3(5.43,5.08,4.71)*disk;
	ALBEDO = gas*(.74+.23*shock+.314*gr.g);
	ALPHA = (.74-.55*sheath)*falloff*(.29+.69*f)*(.81+.138*sin(wind*15.+phase));
}
