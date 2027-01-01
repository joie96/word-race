#include "stone_fields.gdshaderinc"
#include "watershed.gdshaderinc"
uniform sampler2D fields : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bedding : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D strata : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D fracture : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sediment : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wear : repeat_enable, filter_linear_mipmap;
uniform sampler2D title_panel : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D nitro_panel : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform int sector = 0;
#ifndef GEOLOGY
#define GEOLOGY sector
#endif
uniform bool terrain = false;
uniform int motion = 0;
uniform float wind = 0.;
uniform vec3 stone : source_color;
uniform vec3 earth : source_color;
uniform vec3 moss : source_color;
uniform float snow_line = 2000.;
uniform sampler2D sky_view : hint_default_white, repeat_disable, filter_linear_mipmap;
uniform float patch_span = 1.;
uniform sampler2D relief : repeat_disable, filter_nearest;
uniform vec2 relief_corner;
uniform float cell_size;
uniform float terrain_stride = 1.;
varying vec3 world_p;
varying vec3 world_n;
varying vec3 local_p;
varying float seed;
varying flat int slot;

// Baked contact light, with texel centres at the patch corners.
float sky_exposure(vec2 xz){
	float size=float(textureSize(sky_view,0).x);
	vec2 uv=((xz-relief_corner)/patch_span*(size-1.)+.5)/size;
	return texture(sky_view,uv).r;
}

// Exact terrain interpolation for the current PlaneMesh subdivision.
float ground_at(vec2 xz){
	vec2 grid=(xz-relief_corner)/(cell_size*terrain_stride);
	ivec2 step_xy=ivec2(int(terrain_stride),0);
	ivec2 corner=clamp(ivec2(floor(grid)*terrain_stride),ivec2(0),textureSize(relief,0)-ivec2(1)-step_xy.xx);
	vec2 f=fract(grid);
	float a=texelFetch(relief,corner,0).r;
	float b=texelFetch(relief,corner+step_xy,0).r;
	float c=texelFetch(relief,corner+step_xy.yx,0).r;
	float d=texelFetch(relief,corner+step_xy.xx,0).r;
	return a+(b-a)*f.x+(c-a)*f.y+(d+a-b-c)*max(0.,f.x+f.y-1.);
}

uniform sampler3D joints : repeat_enable, filter_linear;
uniform sampler2D embers : source_color, repeat_enable, filter_linear_mipmap;
vec4 triplanar(sampler2D tex,vec3 p,vec3 a){
	vec4 x=texture(tex,p.zy);
	vec4 y=texture(tex,p.xz);
	vec4 z=texture(tex,p.xy);
	return x*a.x+y*a.y+z*a.z;
}

// Bend two differently oriented bands of refracted light with a slower
// current. Use the same coordinates on the seafloor and the sunken city.
float ocean_light(vec3 p){
	vec2 at=p.xz*.011+p.y*vec2(.0031,-.0024);
	vec3 flow=texture(fields,at*.289+wind*vec2(.0009,-.0006)).rgb;
	vec2 ripple=at+.12*(flow.rg-.5);
	float a=texture(fracture,ripple+wind*.003).b;
	vec2 crossflow=mat2(vec2(.42,.64),vec2(-.64,.42))*at;
	float b=texture(fracture,crossflow-.098*(flow.gr-.5)-wind*.005).b;
	return smoothstep(.59,1.08,a+b)*(.26+.93*smoothstep(.13,.77,flow.r));
}
