shader_type spatial;
render_mode cull_disabled, unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform float time = 0.;
varying float facing;

void vertex(){
	// Up is the local road normal even on a vertical turbo strip.
	vec3 dir=normalize(MODEL_MATRIX[2].xyz);
	facing=dot(dir, normalize(CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz));
	VERTEX.y+=4.7+.16*sin(time*4.3);
}

void fragment() {
	vec2 uv=UV;
	float x=abs(uv.x*2.-1.);
	float y=uv.y + .196*x;
	float width=max(.003,fwidth(y));
	float pulse=.5+.5*cos(time*6.28);
	float bottom=.69+.034*pulse;
	float top=.391+.034*pulse;
	float first=abs(y-bottom);
	float next=abs(y-top);
	float rim=1.-smoothstep(.77,1.,x);
	float core=(1.-smoothstep(.054-width,.055+width,first))*.92;
	core+=(1.-smoothstep(.053-width,.054+width,next))*mix(.39,.92,pulse);
	float blur=exp(-min(first,next)*14.)*.73;
	float shafts=.56+.44*sin(311.*x+3.1*time);
	float tail=exp(-abs(y-.58)*4.7)*shafts*(1.-smoothstep(.14,.58,x));
	// The pad and arrow share the per-camera distance fade in Objects.
	float fade=smoothstep(10.,23.,-VERTEX.z);
	fade*=smoothstep(.07,.55,facing);
	ALBEDO=mix(vec3(.047,.23,1.8),vec3(.59,1.11,2.4),1.-smoothstep(.15,.83,x))*core;
	ALBEDO+=vec3(.04,.37,1.71)*blur+vec3(.37,.74,1.41)*tail*.54;
	ALPHA=fade*rim;
}
