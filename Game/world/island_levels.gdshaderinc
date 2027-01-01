// For the two narrow transition intervals the native index buffer draws a
// pair of consecutive LODs. A stable complementary mask picks one per pixel.
// Stems, leaf edges and shadow use the very same per-camera thresholds.
instance uniform vec3 leaf_center = vec3(0.);
instance uniform vec3 leaf_radius = vec3(0.);
instance uniform vec3 leaf_edges = vec3(0.);
global uniform mat4 foliage_lenses;
uniform ivec2 garden_first;
varying flat vec2 garden_mask;

vec2 garden_levels(vec3 eye,int index){
	float pixels=0.;
	for(int j=0;j<4;j++){
		vec4 lens=foliage_lenses[j];
		vec3 delta=lens.xyz-eye;
		if(lens.w>0. && dot(delta,delta)<.0004){
			pixels=lens.w;
			break;
		}
	}
	// A light bake or a tool camera has no racing lens. Keep its silhouette.
	if(pixels<.001) return vec2(0.,1.);
	vec3 outside=max(abs(eye-leaf_center)-leaf_radius,vec3(0.));
	float projected=length(outside)/pixels;
	vec2 changed=smoothstep(.668*leaf_edges.xy,.957*leaf_edges.xy,vec2(projected));
	if(index<garden_first.x)return vec2(changed.x,1.);
	if(garden_first.y<0)return vec2(0.,changed.x);
	if(index<garden_first.y)return vec2(changed.y,changed.x);
	return vec2(0.,changed.y);
}

float garden_pixel(vec2 p){
	return fract(52.982*fract(dot(floor(p),vec2(.06711056,.00583715))));
}
