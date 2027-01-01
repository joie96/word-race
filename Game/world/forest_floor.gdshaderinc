// Shared forest floor, continuous between raised planting banks and
// the heightfield. All scans use metres in the same world coordinates.
#include "projections.gdshaderinc"
uniform sampler2D carpet : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D carpet_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 cast_tile = vec4(0.);
uniform sampler2D cast_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cast_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cast_arm : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;

void leaf_litter(vec3 p, inout vec3 n, out vec3 base, out float ao, out float rough, out float lush){
	vec3 axis=abs(n);
	// The same moss grows in the stone vaults. Keep twigs and
	// broadleaf litter visible wherever the moss thins out.
	vec3 w=projection_weights(p,n);
	vec3 m=p*.0213;
	vec3 broad=texture(fields,m.zy).rgb*w.x+texture(fields,m.xz).rgb*w.y+texture(fields,m.xy).rgb*w.z;
	vec3 chart=p*vec3(1.,-1.,1.)*(cast_tile.x*.284);
	vec3 litter;
	vec3 arm;
	vec3 grain;
	scan_stone(cast_albedo,cast_arm,cast_normal,chart,w,litter,arm,grain);
	grain=(grain-n*dot(n,grain))*cast_tile.z;
	vec3 patch=p*vec3(.0326,-.0326,.0326);
	vec3 moss_rgb=stone_sample(carpet,patch,w);
	// Shift the transition onto naturally green patches. The
	// broad mask does not move when the temperature of the light changes.
	float dry=smoothstep(.22,1.31,(litter.r-litter.g)/(.01+litter.g));
	float moisture=.227*broad.r+.364*broad.g+.247*broad.b+.163*(1.-dry);
	float coat_area=smoothstep(.317,.687,moisture+.059*axis.y+.133*moss_rgb.g);
	float cover=coat_area*(1.-.383*dry);
	vec3 soil=litter*mix(vec3(.29,.661,.389),vec3(.617,.793,.672),dry);
	vec3 carpet_rgb=moss_rgb*vec3(1.602,1.855,1.575);
	vec3 bed=mix(soil,carpet_rgb,cover)*(.775+.437*broad.b);
	float contact=.349+.651*arm.r;
	base=bed*contact*(.86+.247*axis.y);
	ao=.223+.777*arm.r;
	lush=cover;
	vec3 tips=rock_normal(carpet_normal,patch,w,n)*.72;
	n=normalize(n+mix(grain,tips,cover));
	rough=.412+.481*arm.g-.108*cover;
}
