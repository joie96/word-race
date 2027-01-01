shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// Seamless surface around the tube. X is arc length in a 90 m period,
// Y is metres from the mouth, UV2.x is metres before the other end.
uniform bool current;
uniform float wind = 0.;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D fracture : repeat_enable, filter_linear_mipmap_anisotropic;
float line(float d,float w){
	float a=max(.002,fwidth(d)*.69);
	return (1.-smoothstep(w-a,w+a,abs(d)))*min(1.,2.*w/a);
}
float gap(float s,float interval){return interval*(fract(s/interval+.5)-.5);}
void fragment(){
	float fringe=min(UV.y,UV2.x);
	float mouth=line(fringe,.54);
	float seal=line(fringe-.83,.137);
	vec3 n=normalize(NORMAL)*(FRONT_FACING?1.:-1.);
	float fresnel=pow(1.-clamp(abs(dot(n,VIEW)),.0,1.),3.);
	if(current){
		// The helical current is lit through the long side of the loop.
		float x=UV.x/90.;
		vec2 chart=vec2(2.*x-.0027*UV.y+.037*wind,UV.y*.0124-.12*wind);
		vec3 mass=texture(fields,chart).rgb;
		vec3 f=texture(fields,chart*vec2(3.,2.15)-.23*mass.gr+vec2(-.144,.21)*wind).rgb;
		vec3 g=texture(fields,chart*vec2(8.,4.73)+.21*f.rb+vec2(.055,-.09)*wind).rgb;
		vec4 crest=texture(fracture,chart*vec2(2.,2.451)+.179*g.rg-.078*wind);
		float caustic=smoothstep(.35,.91,crest.b*1.1+g.g*.52);
		float air=smoothstep(.39,.881,mass.r*.18+f.g*.56+g.r*.34);
		float transmission=clamp(.53+.45*cos(x*6.283185-.871+.16*mass.r+.13*sin(.047*UV.y))+air*.36-.1,.0,1.);
		vec3 ocean=mix(vec3(.002,.021,.058),vec3(.003,.394,.326),transmission);
		vec3 foam=mix(ocean,vec3(.021,.863,.749),smoothstep(.21,.89,air*transmission));
		vec3 hue=foam*(.44+transmission*.71)+vec3(.03,.81,.76)*(.29+.89*air)*caustic*transmission;
		ALBEDO=mix(hue*.17,vec3(.18,.26,.33),mouth);
		EMISSION=hue*(1.-mouth)+vec3(.1,.79,1.)*seal;
		NORMAL_MAP=vec3(.5+.124*(g.rg-.5),1.);
		ALPHA=1.;
		METALLIC=.15;
		ROUGHNESS=.55;
	}else{
		vec2 coords=vec2(UV.x/30.,UV.y*.034);
		vec3 bubble=texture(fields,coords*vec2(3.,1.16)+vec2(.018,-.012)*wind).rgb;
		vec4 tide=texture(fracture,coords+vec2(.044,-.011)*wind+.079*bubble.xy);
		float seam=line(gap(UV.y,10.64),.034);
		float joint=line(gap(UV.x,7.5),.016);
		float cable=line(gap(UV.x,30.),.196);
		float clip=line(abs(gap(UV.x,30.))-.28,.061);
		float trace=smoothstep(.56,.91,tide.b+.34*bubble.g);
		float brace=max(mouth,max(cable,clip));
		ALBEDO=mix(vec3(.032,.219,.311),vec3(.041,.062,.088),brace);
		ALBEDO=mix(ALBEDO,vec3(.781,.18,.044),mouth);
		EMISSION=vec3(.036,.278,.327)*(.16+.51*trace+fresnel)+vec3(.38,.56,.63)*max(seam,joint)*.221;
		EMISSION+=vec3(.68,.27,.11)*clip+vec3(1.,.46,.036)*seal;
		METALLIC=.35;
		ROUGHNESS=.134+.084*bubble.r;
		NORMAL_MAP=vec3(mix(vec2(.5),tide.rg,.087),1.);
		ALPHA=clamp(.073+.033*bubble.r+.09*trace+.144*fresnel+.31*max(seam,joint)+brace+seal,.068,1.);
	}
}
