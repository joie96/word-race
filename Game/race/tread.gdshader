shader_type spatial;
uniform float radius = .42;
uniform vec4 stripe : source_color;
uniform bool mud = false;
uniform float outward = 1.;
uniform sampler2D ink : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
varying vec3 pos;
varying vec3 tangent;

void vertex() {
	pos=VERTEX;
	tangent=(MODELVIEW_MATRIX*vec4(0.,-pos.z,pos.y,0.)).xyz;
}
float line(float d,float s) {
	float w=max(.001,fwidth(d));
	return (1.-smoothstep(s,s+w,abs(d)))*min(1.,s*1.6/w);
}
float groove(float x,float s) {
	float aa = max(.001,fwidth(x));
	return mix(1.-smoothstep(s,s+aa,abs(fract(x)-.5)),s*2.,smoothstep(.05,.46,aa));
}
void fragment(){
	float r=length(pos.zy)/radius;
	float t=atan(-outward*pos.z,pos.y)/TAU;
	float pin=line(r-.807,.011);
	float ridge=line(r-.923,.005)+line(r-.94,.0028);
	vec2 uv=vec2(fract(2.*t+.5)*2.-.5,.5+(.865-r)*9.35);
	float bounds=max(abs(uv.x-.5),abs(uv.y-.5));
	float stamp=texture(ink,uv).a*(1.-smoothstep(.475,.499,bounds))*step(.01,outward*pos.x);
	float bars=groove(t*114.-r*.78,.124)*line(r-.87,.028)*step(.30,abs(uv.x-.5))*
			smoothstep(.57,.74,abs(uv.x-.5));
	float n=texture(noise_map,pos.yz*.97+pos.xy*.43).b;
	float side=abs(pos.x);
	float running=smoothstep(.935,.99,r);
	float block=t*(mud ? 28. : 53.)+(.16+side*2.35)*smoothstep(.02,.14,side);
	float cuts=groove(block,mud?.14:.064);
	float sipe=groove(block*2.+side*5.42,.046)*.58;
	float tread=max(cuts+sipe,max(line(side-.078,mud?.013:.006),line(side-.021,.006)));
	tread=clamp(tread*running,0.,1.);
	vec3 rubber=mix(vec3(.016,.017,.021),vec3(.003,.004,.006),tread*.88+ridge*.54);
	vec3 base = rubber*(.86+.25*n+bars*.46);
	ALBEDO=mix(mix(base,stripe.rgb,pin*.63),vec3(.68,.66,.59),stamp*.865);
	ROUGHNESS=.719-.23*max(pin,stamp)+tread*.081+.05*n;
	SPECULAR=.26;
	// Moulded edges catch the light tangentially to each groove.
	float bevel=sin(TAU*block)*(1.-smoothstep(.10,.39,fwidth(block)));
	NORMAL=normalize(NORMAL+.36*tangent*bevel*running);
}
