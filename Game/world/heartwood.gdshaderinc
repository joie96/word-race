// The canopy trees, giant fig arches and nursery acacias share one bark
// library at the texture resolution selected for this race.
uniform bool old_growth = false;
uniform vec4 fig_tile = vec4(1.,10.,1.,1.);
uniform sampler2D fig_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D fig_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D fig_arm : repeat_enable, filter_linear_mipmap;

#include "tissue.gdshaderinc"

void heartwood(vec3 p,vec2 chart,vec3 n,float shade,float phase,float distance_m,
				out vec3 color,out vec3 surface,out float occlusion,out float roughness,out float wet) {
	// Integer circumferences keep the grain seamless around the branch.
	// Broad damp patches vary continuously in space. A fixed coarse mip
	// avoids bending or blurring the actual crevices with their own detail.
	const vec3 L=vec3(.213,.715,.072);
	vec2 wood=chart*vec2(1.,-8.1*fig_tile.x*fig_tile.w)+phase*vec2(.673,.819);
	vec2 rain=vec2(dot(p,vec3(.034,.009,.027)),dot(p,vec3(-.017,.041,.013)))+phase;
	vec3 climate=textureLod(fig_albedo,rain,max(1.,log2(float(textureSize(fig_albedo,0).x)) - 6.)).rgb;
	float scale=dot(climate,L)*fig_tile.y;
	float shift=sin(.471*chart.y+phase*6.)+.61*sin(.735*chart.y+phase*9.11);
	wood.x+=.145*shift;
	wood.y+=.219*sin(dot(p,vec3(.147,.061,.163))+phase*9.61);
	vec2 twin=vec2(wood.x-.047*wood.y,wood.y*1.433)+vec2(.473,.792);
	vec3 tint=texture(fig_albedo,wood).rgb;
	vec3 second=texture(fig_albedo,twin).rgb;
	vec3 arm=texture(fig_arm,wood).rgb;
	vec2 groove=texture(fig_normal,wood).xy;
	vec2 grain=texture(fig_normal,twin).xy;
	float blend=smoothstep(.71,1.237,scale+.221*shift);
	float weight=clamp(.117+.726*blend+.133*fig_tile.y*(dot(second-tint,L)),.0,1.);
	vec3 coat=mix(tint,second,weight);
	float value=dot(coat,L);
	float lightness=clamp(value*fig_tile.y,.04,2.4);
	float cavity=mix(arm.r,smoothstep(.086,.95,fig_tile.y*dot(second,L)),weight);
	float recess=1.-smoothstep(.24,.88,.53*lightness+.53*cavity);
	float ridge=smoothstep(.84,1.86,lightness);
	vec3 pigment=coat/max(.017,value);
	vec3 timber=mix(vec3(.023,.007,.004),vec3(.163,.081,.036),smoothstep(.36,1.12,lightness));
	timber=mix(timber,vec3(.371,.21,.115),ridge*.67);
	timber*=mix(vec3(1.),min(vec3(1.6),pigment),.31);
	timber*=mix(vec3(.867,.941,1.16),vec3(1.104,1.049,.873),phase);
	// The green in the scanned bark selects the moss. Broader humid
	// patches cross seams and carry across the folds of both root faces.
	float green=dot(coat,vec3(-.73,1.,-.27))/(.012+value);
	float stain=dot(climate,vec3(-.73,1.,-.27))/(.012+dot(climate,L));
	float cover=.68*green+.32*stain+.087*n.y+.034*recess+.052*(1.-shade);
	float damp=smoothstep(-.068,.111,cover);
	float velvet=smoothstep(.01,.108,cover);
	float lichen=smoothstep(.118,.216,green)*(.6-.42*stain);
	vec3 moss=mix(vec3(.009,.051,.011),vec3(.203,.354,.047),smoothstep(.29,1.36,lightness));
	timber=mix(timber,vec3(.207,.146,.069),damp*.105);
	moss=mix(moss,vec3(.361,.458,.165),lichen);
	color=mix(timber,moss,.845*velvet)*(.214+.831*shade*shade)*(.48+.61*cavity);
	occlusion=mix(.28,1.,shade)*(.38+.62*cavity);
	roughness=clamp(.17+.62*arm.g+.13*velvet-.164*damp+.06*recess,.34,.92);
	wet=.047+.131*damp*(1.-velvet);
	vec2 d=(mix(groove,grain,weight)*2.-1.)*vec2(1.,-1.);
	float focus=1.-smoothstep(118.,381.,distance_m);
	surface=normalize(n+growth_gradient(p,n,wood,d)*focus*fig_tile.z*1.173);
}
