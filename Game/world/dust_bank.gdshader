shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled;
uniform sampler2D fields: filter_linear_mipmap,repeat_enable;
uniform sampler2D opaque: hint_depth_texture,filter_nearest,repeat_disable;
uniform int pattern;
uniform float wind;
uniform float reach;
varying vec3 world_p;
varying flat vec3 centre;

void vertex(){
	centre=MODEL_MATRIX[3].xyz;
	if(pattern<10){
		VERTEX.y+=2.76*sin(wind*.52+VERTEX.x*.058+VERTEX.z*.15);
	}else{
		VERTEX.xz+=UV2.y*vec2(4.1*sin(UV.y*7.+wind*.81+UV2.x),2.3*cos(UV.y*6.-wind*.52));
	}
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	float dist=distance(world_p,CAMERA_POSITION_WORLD);
	float r=distance(centre,CAMERA_POSITION_WORLD)/reach;
	float opacity=(1.-smoothstep(1.09,2.44,r))*smoothstep(4.,24.,dist);
	if(opacity<.001) discard;
	// Soft contact at the opaque cliff, rail, trees and car.
	vec4 surface=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,textureLod(opaque,SCREEN_UV,0.).x,1.);
	float gap=-surface.z/max(surface.w,.00001)+VERTEX.z;
	opacity*=smoothstep(.0,7.3,gap);
	bool column=pattern>10;
	int kind=pattern%10;
	float angle=UV2.x*4.571;
	float time=wind*(kind==6?.29:.147);
	vec2 uv=UV;
	vec2 scroll=vec2(.0);
	if(column){
		uv.x*=.57;
		uv.y*=1.8;
		scroll=vec2(-time*.88,-time*.63);
		if(kind==6)scroll.y=time*2.9;
	}else{
		uv.x*=3.;
		scroll=vec2(-time*1.47,-time*.065);
	}
	vec2 atlas=uv+angle+scroll;
	vec3 large=texture(fields,atlas*.46).rgb;
	vec3 medium=texture(fields,atlas*1.31+large.rg*.145+vec2(time*.23,0.)).rgb;
	float grain=texture(fields,atlas*4.61+medium.rb*.24).r;
	float f=large.g*.41+medium.b*.46+grain*.13;
	float x=abs(2.*UV.x-1.);
	float y=UV.y;
	float soft=smoothstep(.15,.83,f);
	float edge=1.-smoothstep(.38,1.,x);
	float power=.47;
	vec3 colour=vec3(.53,.73,.77);
	if(kind==1){colour=vec3(.75,.91,1.05);power=.61;}
	else if(kind==2 || kind==3){colour=mix(vec3(.33,.096,.018),vec3(.98,.56,.14),soft);power=.68;}
	else if(kind==4){colour=mix(vec3(.012,.029,.045),vec3(.15,.28,.36),soft);power=.76;}
	else if(kind==6){colour=vec3(.47,.87,.91);power=.33;}
	else if(kind==7){colour=mix(vec3(.068,.022,.03),vec3(.45,.16,.066),soft);power=.59;}
	else if(kind==8){
		// Dark ash trails the bright fountain, with a heated core near
		// the vent and a cool blue-grey silhouette at altitude.
		float heat=1.-smoothstep(.078,.39,y+.082*x+.1*(soft-.5));
		float flash=.72+.31*sin(1.73*wind+.37-6.*y);
		vec3 ash=mix(vec3(.135,.107,.099),vec3(.039,.032,.051),soft);
		colour=mix(ash,vec3(1.52,.194,.019)*flash,heat);
		power=.48;
	}
	if(column){
		edge=(1.-smoothstep(.16+.27*soft,.99,x))*smoothstep(.0,.121,y)*(1.-smoothstep(.57,1.,y));
		opacity*=edge*(.17+.84*soft)*min(1.,power*1.46);
	}else{
		float trough=.98*abs(y-.51);
		float body=1.-smoothstep(.05,.46,trough+.173*(1.-soft));
		opacity*=edge*body*soft*power;
	}
	ALBEDO=colour;
	ALPHA=clamp(opacity,.0,.82);
}
