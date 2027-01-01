uniform sampler2D silhouette : source_color, filter_linear_mipmap, repeat_disable;
uniform float wind = 0.;
uniform bool shrub = false;
uniform bool palmette = false;
uniform bool acacia = false;
uniform bool rooted_crown = false;
uniform float height = 30.;
varying vec3 local_p;
varying vec3 world_p;
varying float seed;
varying vec2 leaf_uv;
varying flat int slot;

// The last quarter contains the separate, narrow palm blades. Match
// their combined silhouette against the distant frond at the first LOD.
float leaf_cutoff(vec2 coords){
	return (palmette && coords.x>.5 && coords.y>.5) ? .322 : .39;
}

// The renderer picks one detail level per cell. Use the same distance
// to the cell's box, including when a camera looks across a corner.
#include "form_mix.gdshaderinc"

float leaf_step(float level,float projected){
	float edge=level<.25?leaf_edges.x:(level<.5?leaf_edges.y:leaf_edges.z);
	return smoothstep(.57*edge,.99*edge,projected);
}

void vertex(){
	// The same eye-to-cell distance controls both the branch bend
	// and the surface dissolve. Resolve it only once per vertex.
	vec3 eye=MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	float projected=screen_error(eye,0.);
	form_mask=vec2(0.,1.);
	if(form_start.x!=0 && projected>=.0)form_mask=form_weight(VERTEX_ID,projected);
	slot = int(floor(UV.x));
	leaf_uv = vec2(-UV.x-1.,UV.y);
	if(acacia && slot==57){
		slot=-1;
		leaf_uv=UV2;
	}
	seed = fract(sin(dot(MODEL_MATRIX[3].xz,vec2(.73,.58)))*193.);
	if(slot<0 && leaf_edges.x>0.){
		bool vertical=palmette||shrub;
		float level=vertical?UV2.y:COLOR.a;
		if(level<.75){
			// The folded shoots store XYZ in vertex colours. Palms and
			// ferns change height only and retain the distance in UV2.
			vec3 shift=(COLOR.rgb*255.-128.)*(1.4/127.);
			if(vertical) shift=vec3(0.,2.*fract(4.*UV2.y)-1.,0.);
			if(projected<.0){
				float pixels=IN_SHADOW_PASS?1600.:VIEWPORT_SIZE.x*.5*PROJECTION_MATRIX[0][0]/1.08;
				projected=length(max(abs(eye-leaf_center)-leaf_radius,vec3(0.)))/max(pixels,.001);
			}
			VERTEX+=shift*leaf_step(level,projected);
		}
	}
	local_p = VERTEX;
	float angle = wind*(1.15+.52*seed)+seed*52.;
	float high = smoothstep(.08,.95,local_p.y/height);
	float sway = sin(angle+local_p.z*.081) + .62*cos(angle*.613+local_p.x*.17);
	// The giant figs grow from a fixed trunk in a separate mesh.
	if(!rooted_crown)VERTEX.x += high*sway*height*.0085;
	if(slot<0){
		float movement = (palmette||shrub) ? UV2.x : smoothstep(.034,1.,1.-fract(leaf_uv.y*2.));
		float flutter = sin(angle*1.73+local_p.x*.63+local_p.z*.33);
		VERTEX.y += movement*(flutter*.14+sway*.11);
		VERTEX.z += movement*.15*cos(angle+local_p.y*.63+local_p.x*.87);
	}
	world_p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
