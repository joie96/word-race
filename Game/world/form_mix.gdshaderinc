// Match the native, per-viewport distance from the eye to the cell's box.
// Only the short transition index buffers contain both sets of triangles.
// The two complementary masks use the same test in depth, shadow and colour.
#ifndef FORM_MIX_INCLUDED
#define FORM_MIX_INCLUDED
instance uniform vec3 leaf_center = vec3(0.);
instance uniform vec3 leaf_radius = vec3(0.);
instance uniform vec3 leaf_edges = vec3(0.);
instance uniform ivec3 form_start = ivec3(0);
global uniform mat4 foliage_lenses;
varying flat vec2 form_mask;

float screen_error(vec3 eye,float fallback){
	float pixels=fallback;
	for(int i=0;i<4;i++){
		vec4 lens=foliage_lenses[i];
		vec3 delta=lens.xyz-eye;
		if(lens.w>0. && dot(delta,delta)<.0004){
			pixels=lens.w;
			break;
		}
	}
	if(pixels<.001)return -1.;
	vec3 outside=max(abs(eye-leaf_center)-leaf_radius,vec3(0.));
	return length(outside)/pixels;
}

vec2 form_weight(int id,float projected){
	bool three_forms=form_start.z>1000000000;
	vec3 progress=smoothstep((three_forms?.665:.744)*leaf_edges,(three_forms?1.09:1.021)*leaf_edges,vec3(projected));
	if(id<form_start.x)return vec2(progress.x,1.);
	if(id<form_start.y)return vec2(progress.y,progress.x);
	if(id<form_start.z)return vec2(progress.z,progress.y);
	return vec2(0.,progress.z);
}

vec2 form_coverage(int id,vec3 eye){
	if(form_start.x==0)return vec2(0.,1.);
	float dist=screen_error(eye,0.);
	// If we are rendering a thumbnail or an inspection camera without
	// registered lenses we don't know the renderer's choice of level.
	if(dist<0.)return vec2(0.,1.);
	return form_weight(id,dist);
}

bool skip_form(vec2 coord,vec2 coverage){
	if(coverage.y-coverage.x>.99999)return false;
	float cell=fract(52.982*fract(dot(floor(coord),vec2(.06711056,.00583715))));
	return cell<coverage.x || cell>=coverage.y;
}
#endif
