shader_type spatial;
render_mode diffuse_burley,cull_back;
#include "terrain_sample.gdshaderinc"
#include "stone_fields.gdshaderinc"
#include "scans.gdshaderinc"
uniform sampler2D fields : repeat_enable,filter_linear_mipmap;
uniform sampler2D lava_course : source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D cliff_albedo : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D cliff_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D cliff_arm : filter_linear_mipmap,repeat_enable;
uniform sampler2D embers : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D crust_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform float wind;
// Per site. x = buried rim elevation, y = lava temperature, z = flow phase.
instance uniform vec3 vent;
varying vec3 world_p;
varying float altitude;

void vertex() {
	altitude=VERTEX.y*.02;
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float ridge=MODEL_MATRIX[3].y;
	float bank=bottom(world_p.xz);
	float shoulder=world_p.y-ridge;
	// Follow the local mountain down. The highest point stays fixed.
	// At the rim descend below every sample, even at the coarsest LOD.
	float descent=min(ridge+1.6,bank);
	float skin=mix(world_p.y,descent+shoulder*.81,UV2.x);
	world_p.y=mix(skin,vent.x,UV2.y);
	VERTEX.y=(world_p.y-ridge)/length(MODEL_MATRIX[1].xyz);
}

void fragment() {
	vec3 base=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
	vec3 geometric=normalize(cross(dFdx(world_p),dFdy(world_p)));
	geometric*=sign(dot(geometric,base));
	base=normalize(mix(base,geometric,.58*UV2.x));
	vec3 weight=pow(abs(base),vec3(3.21));
	weight/=max(.001,dot(weight,vec3(1.)));
	vec3 p=stone_space(fields,world_p)/20.;
	vec3 rock;
	vec3 face_arm;
	vec3 detail;
	scan_stone(cliff_albedo,cliff_arm,cliff_normal,p*vec3(1.,-1.,1.),weight,rock,face_arm,detail);
	detail=.5*(detail-base*dot(detail,base));
	vec3 grain=texture(fields,world_p.xz*.012+.007*world_p.yy).rgb;
	vec3 ash=texture(fields,p.xz*1.72+p.y*.417).rgb;
	vec2 channel=UV+(ash.rg-.5)*.028+(grain.rg-.5)*.022;
	vec3 path=texture(lava_course,channel).rgb;
	// Secondary streams follow deep ravines just below the crown.
	vec2 uv=UV-.5;
	vec2 split=mat2(vec2(.556,.831),vec2(-.831,.556))*uv;
	vec3 branch=texture(lava_course,.5+split*.82+(ash.bg-.5)*.036).rgb;
	float heat=smoothstep(.082,.57,path.r-path.b);
	heat=max(heat,.68*smoothstep(.42,.93,branch.r-branch.b)*smoothstep(.15,.83,altitude));
	float trails=smoothstep(.046,.136,path.r-path.b);
	float band=sin(p.y*12.7+grain.g*7.7+ash.r*2.7);
	float soot=.43+.36*grain.g+.284*ash.r+.087*band;
	rock=(vec3(.039,.024,.021)+rock*vec3(1.43,1.14,1.02))*soot*(.78+.39*path.r);
	rock*=1.-.44*trails;
	rock*=.73+.58*smoothstep(.12,.86,ash.b*grain.g);
	// Downhill UV motion, animated on the same scan as the lava sea.
	float t=wind*(.124+.029*vent.y)+vent.z;
	vec2 run=vec2(dot(world_p.xz,vec2(.056,-.074)),world_p.y*.09+t)+grain.rg*.43;
	vec3 stream=texture(embers,run).rgb;
	float melt=.238*stream.r+.28*ash.g+.335*grain.b+.27*stream.g;
	float active=heat*vent.y;
	vec3 coal=mix(vec3(.41,.013,.001),vec3(2.36,.349,.017),smoothstep(.078,.82,melt));
	vec3 flare=mix(coal,vec3(4.5,1.65,.084),smoothstep(.63,1.04,melt+.2*heat)*heat);
	float glint=smoothstep(.72,1.16,melt+.33*grain.g)*trails;
	ALBEDO=mix(rock,vec3(.326,.038,.003),clamp(active*.83,0.,1.));
	EMISSION=flare*(1.34*active+.315*glint*vent.y);
	float cold=face_arm.g;
	ROUGHNESS=mix(.56+.36*cold,.384,heat);
	vec2 swell=texture(crust_normal,run).rg-.5;
	detail=mix(detail,vec3(swell,0.),heat);
	NORMAL=normalize((VIEW_MATRIX*vec4(base+detail*.97,0.)).xyz);
}
