shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix;
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
uniform float wind = 0.;
uniform bool green = false;

varying vec3 local;
varying vec3 eye;
void vertex() {
	local=VERTEX;
	eye=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
}

void fragment() {
	vec3 n=normalize(NORMAL)*(FRONT_FACING?1.:-1.);
	float fresnel=pow(1.-clamp(dot(n,VIEW),0.,1.),2.3);
	vec3 p=normalize(local);
	float inlet=smoothstep(.71,.95,abs(p.z));
	vec2 uv=vec2(atan(p.y,p.x)*.15915494,asin(p.z)*.31831);
	vec2 pane=fract(uv*vec2(36.,28.));
	vec2 edge=min(pane,1.-pane);
	float lip=1.-smoothstep(.0,.049,min(edge.x,edge.y));
	float dust=texture(fields,uv*vec2(9.,6.)+vec2(.005,.0)*wind).r;
	vec3 tint=green?vec3(.014,.443,.068):vec3(.024,.068,.142);
	float hatch=mod(floor(uv.x*36.)+floor(uv.y*28.),2.);
	tint=mix(tint,vec3(.031,.431,.327),hatch*(green?.237:.092));
	ALBEDO=mix(tint,vec3(.013,.029,.034),lip);
	ROUGHNESS=.159+.086*dust;
	METALLIC=.268;
	CLEARCOAT=.66;
	EMISSION=tint*(.27+.26*dust+.94*inlet)*(1.-lip);
	ALPHA=clamp(.19+.23*fresnel+.092*dust+.46*inlet+.68*lip,.0,.982);
	if (green && dot((eye-local)*vec3(1.,1.,.845),local)<0.){
		// In the first garden the inside face of the shell is a bank
		// of warm grow lights. The outer green coating remains visible
		// from the preceding turn.
		float ribs=abs(fract(uv.y*14.+.5)-.5);
		float edge_lamp=1.-smoothstep(.096,.117,ribs);
		float channel=1.-smoothstep(.022,.069,abs(ribs-.216));
		float stripe=1.-smoothstep(.004,.109,abs(fract(uv.x*9.+.5)-.5));
		float close=1.-smoothstep(.56,.91,inlet);
		vec3 bronze=mix(vec3(.048,.019,.023),vec3(.39,.133,.029),ribs*1.6);
		ALBEDO=mix(bronze,vec3(.014,.009,.021),max(stripe,lip));
		vec3 ir=vec3(1.12,.249,.029)*(.44*dust+.22+.12*hatch);
		EMISSION=ir*close*(.247+edge_lamp+channel*.71)*(1.-.91*lip);
		EMISSION+=vec3(.031,.145,.326)*inlet;
		ALPHA=.938;
	} else if (!green) {
		EMISSION+=vec3(.27,.128,.004)*inlet*lip;
		ALPHA=clamp(.142+.274*fresnel+.121*dust+.451*lip,.0,.87);
	}
	NORMAL=n;
}
