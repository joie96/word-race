

uniform sampler2D fields : repeat_enable, filter_linear_mipmap_anisotropic;
uniform int sector=1;


float ink(float v,float width){
	float feather=max(.002,fwidth(v));
	return (1.-smoothstep(width,width+feather,abs(v)))*min(1.,width*1.7/feather);
}

void fragment() {
	vec2 p=vec2((UV.x-.5)*22.,UV.y*16.);
	vec3 dots=texture(fields,p*vec2(.135,.061)).rgb;
	float x=abs(p.x);
	float y=p.y;
	float border=smoothstep(8.,8.09,x);
	float seam=ink((fract(y/6.)-.5)*6.,.015);
	float guide=ink(x-8.5,.072)+ink(x-9.08,.038)+ink(x,.033);
	float rivet=ink(length(vec2(x-8.81,mod(y,6.)-3.18)),.052);
	float tire=0.5+.5*cos(x*2.7+.05*dots.r);
	float panel=(y+x*.55);
	float arrow=ink((fract(panel/12.)-.5)*12.,1.43);
	float stripe=ink(x-4.18,3.72);
	float launch=step(1371.,y)-step(1408.,y);
	vec3 coat=vec3(.01,.056,.39);
	vec3 lit=vec3(0.);
	if(sector==1){
		coat=mix(vec3(.055,.108,.19),vec3(.076,.199,.32),stripe*(.18+arrow*.42));
		coat=mix(coat,vec3(.67,.75,.91),max(guide,ink(x-9.86,.47)*step(.5,fract((y+x)/4.))));
		coat=mix(coat,vec3(.015,.083,.46),border*.55);
		coat=mix(coat,vec3(.94,.56,.025),ink(x-9.83,.8)*step(.5,fract((y+x*.84)/4.8)));
		lit+=launch*vec3(.025,.15,.95)*(.8+1.6*arrow);
		#ifdef GLASS
			// A sparse fritted pattern, with structural steel visible through the glazing.
			float mask=max(guide,max(border,ink(x,1.26)));
			float truss=max(ink(x-3.98,.09),max(ink(x-6.44,.09),seam));
			ALPHA=mix(.37,.99,max(mask,truss));
			coat=mix(vec3(.093,.269,.405),coat,clamp(mask+truss,0.,1.));
			coat=mix(coat,vec3(.15,.21,.29),truss);
		#endif
	} else {
		coat=mix(vec3(.014,.049,.35),vec3(.022,.18,.77),dots.r*.57+.21);
		coat=mix(coat,vec3(.008,.015,.073),.44*border);
		float center=mix(ink(x-3.6,.16),stripe,.7);
		float paint=arrow*center;
		paint=max(paint,ink(x-9.62,.76)*step(.5,fract((y-x*.71)/5.4)));
		coat=mix(coat,vec3(1.,.66,.018),paint);
		coat=mix(coat,vec3(.28,.61,.92),clamp(guide+seam*.33,0.,1.));
		lit+=vec3(.024,.12,.43)*guide+vec3(.24,.122,.003)*paint;
	}
	ALBEDO=coat*(.985 + dots.b*.04 + .077*dots.g - .04*tire - .55*seam - .59*rivet);
	ROUGHNESS=.238+.057*dots.g+.05*dots.b+.086*tire+.17*seam;
	METALLIC=.18;
	SPECULAR=.48;
	CLEARCOAT=.44;
	CLEARCOAT_ROUGHNESS=.25+.18*tire;
	EMISSION=lit;
	NORMAL_MAP=vec3(.484+dots.gb*.032,1.);
}
