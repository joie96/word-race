shader_type spatial;
#include "diecast.gdshaderinc"
// Ten face finishes. UV.x codes match the finish table in fabrication.py.
uniform vec4 lacquer : source_color;
uniform vec4 stripe : source_color;

void fragment() {
	int f=int(UV.x*10.);
	vec3 base=vec3(.012,.017,.024);
	float rough=.42;
	float metal=.28;
	float glow=.045;
	if(f==1){
		base=vec3(.144,.17,.22); rough=.29; metal=.78;
	} else if(f==2){
		base=vec3(.72,.79,.86); rough=.194; metal=.88;
	} else if(f==3 || f==4){
		base=f==3?lacquer.rgb:stripe.rgb; rough=.22; metal=.32;
	} else if(f==5){
		base=vec3(.62,.346,.108); rough=.264; metal=.81;
	} else if(f==6){
		base=vec3(.815,.925,1.); rough=.176; glow=1.05;
	} else if(f==7){
		base=vec3(.89,.013,.003); rough=.172; glow=.6;
	} else if(f==8){
		base=vec3(.002,.003,.006); rough=.62; metal=.09;
	} else if(f==9){
		base=vec3(1.,.361,.042); rough=.17; glow=.74;
	}
	ALBEDO=base;
	ROUGHNESS=rough;
	METALLIC=metal;
	SPECULAR=.51;
	CLEARCOAT=f==3 || f==4?.81:.27;
	CLEARCOAT_ROUGHNESS=.22;
	EMISSION=base*glow;
	if(light_pair.x>=0.){
		vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,normalize(NORMAL));
		vec3 env=reflection(ray,ROUGHNESS,length(VERTEX));
		RADIANCE=vec4(env*1.72,.91);
		EMISSION+=env*(.018*metal);
	}
}
