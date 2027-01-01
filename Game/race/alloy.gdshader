shader_type spatial;
#include "diecast.gdshaderinc"
// One surface combines the barrel, spokes, drilled rotor and fasteners.
// The material index is constant per face. UV.y is available for future tooling.
uniform vec4 stripe : source_color;
varying vec3 local;
void vertex() {
	local=VERTEX;
}

void fragment() {
	int finish=int(UV.x*5.);
	vec3 base=vec3(.668,.714,.77);
	float rough=.217;
	float metal=.917;
	if(finish==1) {
		base=vec3(.177,.199,.23);
		rough=.338;
	} else if(finish==2) {
		base=vec3(.007,.009,.014);
		rough=.498;
		metal=.31;
	} else if(finish==3) {
		base=stripe.rgb;
		rough=.199;
		metal=.36;
	} else if(finish==4) {
		base=vec3(.547,.279,.082);
		rough=.27;
	}
	// Circular tool marks fade with distance to avoid strobing.
	float marks=length(local.yz)*593.;
	float visible=1.-smoothstep(.42,3.,fwidth(marks));
	float gain=sin(marks)*visible;
	float ao=mix(.59,1.,smoothstep(.01,.19,abs(local.x)));
	ALBEDO=base*ao*(1.+gain*.071);
	ROUGHNESS=rough+.048*gain;
	METALLIC=metal;
	SPECULAR=.51;
	CLEARCOAT=finish==3?.76:.27;
	CLEARCOAT_ROUGHNESS=.23;
	EMISSION=base*ao*.057;
	if(light_pair.x>=0.) {
		vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,normalize(NORMAL));
		vec3 env=reflection(ray,ROUGHNESS,length(VERTEX));
		RADIANCE=vec4(env*1.73,.91);
		EMISSION+=env*(.018*metal);
	}
}
