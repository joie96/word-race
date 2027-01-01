shader_type spatial;
render_mode cull_disabled, depth_draw_never;
#include "stone_fields.gdshaderinc"
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
uniform sampler2D fracture : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 local;
varying vec3 world_p;

void vertex(){
	local=VERTEX;
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	vec3 n=normalize(NORMAL);
	if(dot(n,VIEW)<.0)n=-n;
	float rim=pow(1.-clamp(dot(n,VIEW),0.,1.),2.);
	vec3 frost_coords=stone_space(fields,world_p);
	vec2 s=(frost_coords.xz+frost_coords.y*vec2(.361,.702))*.0143;
	vec3 grain=texture(fields,s).rgb;
	vec3 pearl=texture(fracture,s*3.1+grain.rr*.056).rgb;
	float cloud=1.-smoothstep(17.,31.,local.y+7.*(grain.g-.51));
	float bead=smoothstep(.33,.86,pearl.b);
	float frost=clamp(cloud*.58+.054*bead+.33*rim,.0,1.);
	vec3 panel=mix(vec3(.167,.39,.56),vec3(.633,.801,.951),frost);
	ALBEDO=panel*(.73+.51*grain.b);
	ROUGHNESS=.107+.326*frost;
	SPECULAR=.74;
	CLEARCOAT=.46;
	EMISSION=vec3(.27,.44,.72)*frost;
	ALPHA=.142+.69*frost;
	NORMAL=n;
}
