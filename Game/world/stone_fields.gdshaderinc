#ifndef STONE_FIELDS_INCLUDED
#define STONE_FIELDS_INCLUDED
// Sampling space for metres of strata, snow and sediment. Read only the
// low frequencies. Shifting by fine noise here would fold the projection
// and replace the close-up relief with blurry mips. The three oblique planes
// give continuous displacements across sharp ledges, ceilings and the ground.
vec3 stone_space(sampler2D maps,vec3 p){
	vec2 a=textureLod(maps,(p.xz+vec2(.367,-.743)*p.y)*.00673,5.1).rg-vec2(.4,.49);
	vec2 b=textureLod(maps,(p.yx+vec2(.576,.291)*p.z)*.00819+vec2(.36,.52),5.2).rg-vec2(.4,.49);
	vec2 c=textureLod(maps,(p.zy-vec2(.757,.391)*p.x)*.00742+vec2(.58,.14),5.3).rg-vec2(.4,.49);
	return p+vec3(a.x,b.x,c.x)*vec3(13.2,8.7,13.4)+vec3(b.y,c.y,a.y)*vec3(3.43,2.52,3.54);
}
#endif
