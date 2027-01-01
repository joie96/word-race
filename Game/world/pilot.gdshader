shader_type spatial;
render_mode cull_back,unshaded,blend_add,depth_draw_never,shadows_disabled,fog_disabled;
// The flare is a small volume above the service stack. A lit tongue curls
// in the crosswind while a shorter blue cone stays attached to the nozzle.
// Integrate from the nearest face to retain depth testing in every view.
uniform sampler2D fields : repeat_enable, filter_linear_mipmap;
uniform float wind;
uniform int samples = 14;
varying flat vec3 eye;
varying vec3 face;

void vertex(){
	eye=(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)/length(MODEL_MATRIX[1].xyz);
	face=VERTEX;
}

void fragment(){
	vec3 dir=normalize(face-eye);
	vec3 extent=vec3(5.,6.,5.);
	vec3 limit=(sign(dir)*extent-face)/mix(dir,vec3(.00001),lessThan(abs(dir),vec3(.00001)));
	limit=mix(limit,vec3(100.),lessThan(abs(dir),vec3(.00001)));
	float stride=min(limit.x,min(limit.y,limit.z))/float(samples);
	vec3 pos=face+vec3(0.,5.73,0.)+dir*(stride*.5);
	vec3 emission=vec3(0.);
	for(int j=0;j<samples;j++){
		float u=clamp(pos.y*.091,.0,1.);
		float phase=wind*4.38-3.1*u;
		vec2 core=pos.xz-u*vec2(1.75+.648*sin(phase),.647*cos(phase*1.41));
		vec2 rise=vec2(0.,-wind*.566);
		vec3 swirl=textureLod(fields,(core*.119+pos.y*vec2(.073,.092))+rise,1.3).rga;
		vec3 break_up=textureLod(fields,(core.yx*.22+pos.y*vec2(-.047,.17))+rise*1.46,2.).bgr;
		float thickness=.91+3.46*u*(1.-u)-.876*u;
		float radius=length(core+(swirl.xy-.5)*(.62+1.846*u)+(break_up.xy-.5)*.51);
		float fuel=smoothstep(-.26,.32,pos.y)*(1.-smoothstep(.597,.99,u-.181*(swirl.z-.5)));
		float heat=fuel*(1.-smoothstep(.03,thickness*2.15,radius));
		float value=heat*(.477+.697*swirl.z+.421*break_up.y);
		float blue=(1.-smoothstep(.051,.186,u))*heat;
		vec3 color=mix(vec3(2.44,.159,.004),vec3(4.81,2.184,.237),smoothstep(.481,.991,value));
		color=mix(color,vec3(.526,1.195,3.55),blue*.836);
		emission+=color*(stride*value*value);
		pos+=stride*dir;
	}
	ALBEDO=emission;
	ALPHA=.78*smoothstep(.0,.052,dot(emission,vec3(1.)));
}
