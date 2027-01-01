shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;
#include "leaf_motion.gdshaderinc"

void fragment(){
	if(skip_form(FRAGCOORD.xy,form_mask))discard;
	ALPHA = slot<0 ? texture(silhouette,leaf_uv).a : 1.;
	ALPHA_SCISSOR_THRESHOLD = leaf_cutoff(leaf_uv);
}
