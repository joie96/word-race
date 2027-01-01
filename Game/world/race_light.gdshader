shader_type spatial;
render_mode cull_disabled, unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D fields: filter_linear_mipmap,repeat_enable;
uniform int pattern;
uniform float wind;
uniform float reach;
uniform bool submerged=false;
uniform float waterline;
uniform vec4 tone:source_color=vec4(1.);
varying vec3 world_p;
varying flat vec3 centre;

void vertex(){
	centre=MODEL_MATRIX[3].xyz;
	float phase=UV2.x*1.912;
	float wave=sin(phase+wind*.43+UV.x*13.);
	if(pattern==2){
		VERTEX.y+=wave*6.+4.*sin(phase-wind*.31+19.*UV.x);
		VERTEX.z+=.86*wave*10.;
	}else if(pattern==3){
		VERTEX.x+=wave*5.;
		VERTEX.y+=wave*3.1;
	}else if(pattern==4){
		float a=wind*.29+sin(UV.x*31.-wind)*.034;
		VERTEX.xy=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*VERTEX.xy;
	}else if(pattern==5){
		VERTEX.y+=1.36*sin(floor(wind*12.)+phase+VERTEX.x*9.);
	}
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	float dist=distance(world_p,CAMERA_POSITION_WORLD);
	float r=distance(centre,CAMERA_POSITION_WORLD)/reach;
	float opacity=(1.-smoothstep(1.11,2.52,r))*smoothstep(6.,28.,dist);
	if(submerged)opacity*=1.-smoothstep(waterline-12.,waterline,world_p.y);
	if(opacity<.001)discard;
	float x=UV.x;
	float y=UV.y;
	float i=UV2.x;
	float phase=wind*.049+i*.18734;
	vec3 rgb=tone.rgb;
	float shape=1.;
	if(pattern<2){
		// Sunbeams taper and split through moving leaves or a water skin.
		float chute=.5+.5*cos((x-.5)*6.283185);
		float t=texture(fields,vec2(x*.34+phase*.18,y*.062+i*.473)).g;
		float detail=texture(fields,vec2(x*.124-phase*.41,y*.038+i*.831)).r;
		float guide=smoothstep(.22,.88,t*.46+detail*.54);
		shape=chute*chute*(.036+.126*guide)*smoothstep(0.,.28,y)*(1.-smoothstep(.48,1.,y));
		if(pattern==1)shape*=1.33+.36*sin(wind*1.19+i);
	}else if(pattern==2){
		// Overlapping folds of the aurora, with bright vertical raylets
		// at the lower hem and a broad violet secondary emission above.
		float bend=.17+.079*cos(x*17.+phase*7.)+.053*sin(x*37.-phase*4.4);
		float v=y-bend;
		float u=x+.008*sin(x*31.+y*4.-phase*5.);
		float ridge=texture(fields,vec2(u*4.65+phase*.48,i*.232+phase*.27)).g;
		float haze=texture(fields,vec2(u*.83+phase*.23,i*.54+y*.013)).b;
		float arc=smoothstep(.0,.046,v)*(1.-smoothstep(.03,.63,v));
		float fringe=exp(-abs(v-.039)*22.);
		shape=(.24*arc+.41*fringe)*(.23+.94*ridge+.73*haze);
		rgb=mix(tone.rgb,vec3(.39,.184,1.67),smoothstep(.034,.49,v));
	}else if(pattern==3 || pattern==4){
		float direction=pattern==3?1.:-1.;
		float stripe=(x*5.+sin(13.*x-phase*8.)*.116)+phase*direction*2.;
		float filament=texture(fields,vec2(.73*stripe,y*.21+i*.28)).g;
		float edge=y-.48-.12*sin(17.*x+i+wind*.66);
		float rill=.45+.55*sin(6.283*stripe);
		shape=(exp(-abs(edge)*7.)*.48+.141)*(.24+.87*rill)*(.29+.92*filament);
		rgb=mix(tone.rgb,vec3(.01,.29,1.78),.54+.46*sin(i+stripe*.86));
		if(pattern==3){
			float point=texture(fields,vec2(x*19.+phase*.74,y*.94)).r;
			shape+=1.16*smoothstep(.75,.96,point)*rill;
		}
		shape*=smoothstep(.0,.18,y)*(1.-smoothstep(.82,1.,y));
	}else{
		// The discharge moves from one crown to the next, without
		// modulating the overall exposure or the directional light.
		float at=fract(wind*.46+i*.237);
		float hit=smoothstep(.02,.104,at)*(1.-smoothstep(.167,.38,at));
		float edge=abs(x*2.-1.);
		float spread=max(.026,fwidth(edge));
		float line=(1.-smoothstep(.021,.067+spread,edge))*min(1.,.165/spread);
		float corona=pow(max(0.,1.-edge),4.);
		shape=(hit*.96+.047)*(line+corona)*UV2.y;
		shape*=smoothstep(.0,.16,y)*(1.-smoothstep(.8,1.,y));
		rgb+=vec3(.92,1.15,1.31)*line;
	}
	if(pattern!=5)shape*=smoothstep(.0,.094,x)*(1.-smoothstep(.906,1.,x));
	ALBEDO=rgb;
	ALPHA=clamp(shape*opacity,0.,1.);
}
