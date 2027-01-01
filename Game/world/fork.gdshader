shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform bool triple = false;
uniform int blocked = -1;
uniform float time = 0.;
varying float facing;

void vertex(){
	vec3 dir=normalize(MODEL_MATRIX[2].xyz);
	facing=dot(dir, normalize(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz));
	// Concave projection with a little parallax at speed.
	VERTEX.z+=.021*VERTEX.x*VERTEX.x;
}
float line(float d,float w) {
	float a=max(.003,fwidth(d)*.69);
	return 1.-smoothstep(w-a,w+a,abs(d));
}
void fragment(){
	vec2 uv=UV-.5;
	float x=abs(uv.x)*2.;
	float y=abs(uv.y);
	float t=time*1.12;
	float window=(1.-smoothstep(.387,.493,y))*(1.-smoothstep(.839,1.,x));
	float pulse=.5+.5*cos(t*6.28-x*8.);
	float shift=triple?.243:0.;
	float local=(x-shift)/(1.-shift);
	float d=local+.48*y;
	float led=line(d-.314,.072)+line(d-.605,.077)+line(d-.899,.073);
	led*=smoothstep(shift,shift+.024,x);
	if(triple){
		float a=uv.y-.89*x;
		led+=max(line(a+.237,.107),line(a-.072,.094))*(1.-smoothstep(.158,.21,x));
	}
	float scan=.5+.5*sin(UV.y*175.9+time*3.);
	scan=mix(scan,.5,smoothstep(.011,.026,fwidth(y)));
	vec3 pixel=vec3(.044,1.73,.516)*(1.+pulse*.7);
	vec3 shine=vec3(.012,.43,.25)*(.41+.25*scan);
	int way = triple ? (x<shift?1:(uv.x<0.?0:2)) : (uv.x<0.?0:1);
	if(way==blocked){
		float middle = triple?(1.+shift)*.5:.5;
		float crossbar = abs(y-abs(x-middle)*.99);
		led = line(crossbar,.066)*(1.-smoothstep(.25,.33,y));
		pixel = vec3(2.4,.36,.013);
		shine = vec3(.79,.07,.004);
	}
	ALBEDO=mix(shine,pixel,led)*(.74+.26*scan);
	float fade=smoothstep(11.,26.,-VERTEX.z)*(1.-smoothstep(137.,202.,-VERTEX.z));
	ALPHA=(.35+.46*led+.099*scan)*window*fade*smoothstep(.16,.684,facing);
}
