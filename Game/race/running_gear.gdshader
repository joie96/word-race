shader_type spatial;
#include "diecast.gdshaderinc"
render_mode cull_disabled;
uniform vec3 accent : source_color;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
varying float slot;
varying vec3 p;
void vertex(){
	slot = floor(UV.x);
	p = VERTEX;
}

void fragment(){
	int k = int(round(slot));
	vec3 c = vec3(.016,.023,.039);
	if(k==1)c=vec3(.044,.051,.069);
	if(k==2)c=vec3(.183,.216,.259);
	if(k==3)c=accent;
	if(k==4)c=vec3(.046,.065,.092);
	if(k==5)c=vec3(.008,.011,.014);
	if(k==6)c=vec3(.12,.098,.086);
	if(k==7)c=vec3(.147,.172,.209);
	if(k==8)c=vec3(.342,.34,.33);
	if(k==9)c=vec3(.42,.165,.037);
	if(k==10)c=vec3(.095,.111,.134);
	if(k==11)c=vec3(.183,.074,.042);
	vec3 grain=texture(fields,(p.xz+p.y*vec2(.763,.819))*3.19).rgb;
	vec3 n=normalize(NORMAL);
	float fres = pow(1.-clamp(abs(dot(n,VIEW)),0.,1.),2.);
	vec3 incoming=mat3(INV_VIEW_MATRIX)*n;
	float recess = smoothstep(.08,.169,p.y);
	float sky = clamp(incoming.y*.36+.71,.24,1.);
	float wear = smoothstep(.71,.95,grain.b);
	ALBEDO = c*(.86+.25*grain.g+wear*.19)*(1.-recess*.32);
	METALLIC = k==3?.31:(k==5?.091:.69);
	ROUGHNESS = (k==0 || k==5 || k==4?.428:.245)+.174*grain.r;
	CLEARCOAT = k==3?.48:.114;
	EMISSION = c*(.047+sky*.073)+vec3(.037,.045,.099)*fres;
	AO = clamp(1.-recess*.48,.18,1.);
	if (light_pair.x>=0.) {
		vec3 reflected=reflection(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n),ROUGHNESS,length(VERTEX));
		RADIANCE=vec4(reflected,.80);
		IRRADIANCE=vec4(.77*energy(incoming),.47);
		EMISSION+=reflected*(.013+.033*fres);
	}
}
