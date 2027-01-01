#include "scans.gdshaderinc"
#include "stone_fields.gdshaderinc"
// The same scan continues along the cooled lava cataracts and the
// interior vaults. Gradients returned here are still in object space.
uniform sampler2D wall_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D wall_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D wall_arm : repeat_enable, filter_linear_mipmap;
uniform vec4 wall_tile;

void wall_surface(vec3 p,vec3 n,vec3 w,float distance_m,
				out vec3 gradient,out vec3 finish){
	vec3 rock=p*wall_tile.x*vec3(1.,-1.,1.);
	vec3 albedo;
	vec3 stone;
	scan_stone(wall_albedo,wall_arm,wall_normal,rock,w,albedo,stone,gradient);
	float close=1.-smoothstep(68.,312.,distance_m);
	gradient=(gradient-n*dot(n,gradient))*wall_tile.z*(.297+close*.52);
	float grain=clamp(dot(albedo,vec3(.2126,.7152,.0722))*wall_tile.y,.21,1.96);
	finish=vec3(stone.rg,mix(.67,1.33,smoothstep(.22,1.83,grain)));
}
