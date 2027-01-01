shader_type spatial;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
varying vec3 loc;
void vertex(){loc=VERTEX;}
void fragment(){
	float r=length(loc.xz);
	float t=atan(loc.z,loc.x);
	vec3 dirt=texture(fields,loc.xz*.19).rgb;
	float groove=1.-smoothstep(.004,.012,abs(r-2.85));
	float outside=step(2.94,r);
	float sector=t/TAU+.5;
	float spoke=(1.-smoothstep(.08,.31,abs(fract(sector*160.)-.5)));
	float cut=1.-smoothstep(.003,.006,abs(r-3.087));
	float rim=step(3.025,r);
	float milling=sin(r*533.)*(1.-smoothstep(.0012,.011,fwidth(r)));
	float beam=pow(abs(cos(t*2.+.031)),12.);
	float sun=smoothstep(.22,.96,beam);
	float ticks=outside*spoke*(1.-smoothstep(3.,3.02,r));
	ALBEDO=mix(vec3(.066,.112,.166),vec3(.008,.015,.035),outside)*(.85+.23*dirt.r-.72*groove+.025*milling);
	ALBEDO=mix(ALBEDO,vec3(.061,.102,.164)*(1.-cut*.74),rim);
	METALLIC=mix(.43,.64,rim);
	ROUGHNESS=.292+.033*dirt.g+.025*dirt.b-.083*rim;
	EMISSION=vec3(.103,.395,.625)*ticks+vec3(.024,.037,.057)*sun*rim;
}
