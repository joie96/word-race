shader_type spatial;
render_mode cull_disabled, diffuse_lambert, world_vertex_coords;
#include "form_mix.gdshaderinc"
#include "pool_motion.gdshaderinc"
uniform sampler2D venation : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec4 pond_steps=vec4(0.,0.,1.,1.);
uniform vec2 pond_axis=vec2(0.,1.);
uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D coverage : hint_default_white, filter_linear_mipmap_anisotropic;
uniform float wind;
uniform int species_id;
uniform float range_m;
uniform float shore_level;
varying vec3 habit;
varying vec3 world_p;
varying flat vec2 plant;
varying float tint_height;

void vertex(){
	vec3 pivot=MODEL_MATRIX[3].xyz;
	float eye_m=length(MAIN_CAM_INV_VIEW_MATRIX[3].xyz-pivot);
	float green=INSTANCE_CUSTOM.x;
	float straw=INSTANCE_CUSTOM.y;
	float phase=INSTANCE_CUSTOM.z;
	float t=clamp((VERTEX.y-pivot.y)/max(.001,MODEL_MATRIX[1].y)*(species_id==2?.228:(species_id==3?.361:1.04)),0.,1.);
	form_mask=form_coverage(VERTEX_ID,MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	habit=vec3(green,straw,phase);
	world_p=VERTEX;
	if(eye_m>range_m){
		world_p=pivot;
	}else if(species_id==4){
		world_p.y+=.018+pond_height(world_p.xz,wind,pond_steps,pond_axis);
	}else{
		// Gusts pass along the bank, with a much smaller independent tip motion.
		float grade=.66*wind+dot(pivot.xz,vec2(.079,-.131));
		float gust=.087+.127*sin(grade)+.056*sin(grade*2.35+phase*6.)+.039*cos(.81*grade+.48*wind+t);
		float displacement=t*t*gust*INSTANCE_CUSTOM.w*(species_id>=2?1.54:1.);
		world_p.xz+=displacement*vec2(.89+.21*green,-.38+.313*phase);
	}
	VERTEX=world_p;
	plant=vec2(1.-smoothstep(range_m*.57,range_m,eye_m),eye_m);
	tint_height=t;
}

void fragment(){
	if(skip_form(FRAGCOORD.xy,form_mask))discard;
	if(plant.x<.9999){
		float pixel=fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
		if(pixel>=plant.x)discard;
	}
	vec4 ink=texture(pigment,UV);
	vec3 sample_leaf=ink.rgb;
	if(species_id>=3){
		if(ink.a<mix(.457,.278,smoothstep(58.,242.,plant.y)))discard;
	}else if(species_id!=2){
		float a=texture(coverage,UV).r;
		float soften=smoothstep(27.,183.,plant.y);
		float cutoff=mix(.347,.14,soften);
		if(a<cutoff)discard;
		// The black texels in these CC0 atlases are empty, not leaf colour.
		sample_leaf/=max(.36,a);
	}
	float green=habit.x;
	float straw=habit.y;
	float seed=habit.z;
	float t=tint_height;
	float tone=dot(sample_leaf,vec3(.243,.672,.085));
	float living=smoothstep(-.037,.041,sample_leaf.g-sample_leaf.r);
	float open=smoothstep(-.18,1.,t);
	float dry=smoothstep(-.16,.41,world_p.y-shore_level);
	vec3 lit=mix(vec3(.061,.227,.029),vec3(.152,.485,.053),green*.81+.19*seed);
	lit=mix(lit,vec3(.514,.396,.061),clamp(straw*.879+.48*(.59-living)+.036*seed,0.,.93));
	vec3 leaf=sample_leaf*vec3(.52,.87,.61)+lit*(.633+.58*tone);
	float normal_curl=.68;
	if(species_id==2)leaf*=vec3(.79,1.08,.88);
	if(species_id>=3){
		// The cutout atlas contains both green leaves and pale seed heads
		// or white blossoms. Retain the natural highlights on the latter.
		vec3 detail=texture(venation,UV).xyz*2.-1.;
		detail.z=sqrt(max(.0,1.-dot(detail.xy,detail.xy)));
		NORMAL=normalize(mix(NORMAL,TANGENT*detail.x+BINORMAL*detail.y+NORMAL*detail.z,.52));
		float pale=smoothstep(.22,.686,tone);
		if(species_id==4){
			float flower=smoothstep(.07,.46,sample_leaf.b);
			vec3 sheen=mix(vec3(.47,1.53,.81),vec3(1.09,1.36,.71),seed);
			leaf=mix(sample_leaf*sheen+vec3(.014,.081,.017),sample_leaf*vec3(1.34,1.131,1.317),flower);
			normal_curl=.22;
			open=1.;
			dry=.93;
		}else{
			leaf=sample_leaf*vec3(.617,1.08,.86)+lit*(.31+.46*tone);
			leaf=mix(leaf,sample_leaf*vec3(.947,.98,.923),pale);
			normal_curl=.43;
		}
	}
	leaf=clamp(leaf,vec3(.007),vec3(1.))*(.787+.374*seed);
	NORMAL=normalize(mix(NORMAL*(FRONT_FACING?1.:-1.),VIEW_MATRIX[1].xyz,normal_curl));
	ALBEDO=leaf*(.31+.69*open)*(.54+.46*dry);
	EMISSION=leaf*(.015+.072*open)*dry;
	ROUGHNESS=species_id==4?.37:.72-.19*open+.12*seed;
	SPECULAR=species_id==4?.33:.16;
	AO=.47+.52*open;
}
