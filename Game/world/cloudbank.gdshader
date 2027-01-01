shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
// A lower, sunlit layer of real 3D density between the flight decks and
// the city. Attenuation towards each sun was pre-integrated in vapour.py.
uniform sampler3D vapour : repeat_enable,filter_linear;
uniform sampler2D fields : repeat_enable,filter_linear_mipmap;
uniform bool morning;
uniform vec3 center;
uniform float wind = 0.;
uniform int steps = 11;
varying vec3 world_p;

void vertex(){
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

// The last 285 m fade to zero opacity. Avoid invisible rays without
// a discard, retaining the hardware depth test through opaque decks.
void fragment(){
	float range_m=length(VERTEX);
	if(range_m>=1570.){
		ALBEDO=vec3(0.);
		ALPHA=0.;
	}else{
		vec3 ray=normalize(world_p-CAMERA_POSITION_WORLD);
		float drop=max(-ray.y,.018);
		vec3 sky=morning?vec3(.705,.934,1.32):vec3(.654,.927,1.21);
		vec3 bright=morning?vec3(1.63,1.59,1.48):vec3(1.86,1.82,1.71);
		vec3 low=morning?vec3(.186,.279,.443):vec3(.141,.266,.391);
		vec3 plane=(world_p-center);
		float ground=length(plane.xz+ray.xz*(plane.y+372.)/drop);
		float veil=smoothstep(672.,1030.,ground);
		float phase=smoothstep(.04,.31,drop);
		vec2 wind_uv=vec2(wind*.0082,wind*.0017);
		vec2 start=plane.xz/638.+wind_uv;
		vec2 step_xz=ray.xz*(146./(drop*638.));
		float jitter=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
		float transmittance=1.;
		vec3 energy=vec3(.0);
		int count=int(mix(float(steps),float(min(steps,7)),smoothstep(786.,1480.,range_m))+.5);
		float rate=(.83+veil*.7)/(max(drop,.29)*float(count));
		float near_edge=1.-smoothstep(.0,.32,drop);
		float large=texture(fields,start*.32).r-.5;
		float cover=.236*large-.176+.218*veil;
		for(int i=0;i<count;i++){
			float t=(float(i)+.446+.108*jitter)/float(count);
			vec3 coord=vec3(start+step_xz*t,1.-t);
			vec3 sample3d=textureLod(vapour,coord,0.).rgb;
			float detail=textureLod(vapour,coord*3.7+vec3(wind_uv*.41,.37),0.).r;
			float mass=sample3d.x+cover+.175*(detail-.441);
			float density=smoothstep(.44,.67,mass)*smoothstep(.03,.29,t);
			float transmission=exp(-density*rate*6.);
			float light=morning?sample3d.y:sample3d.z;
			float fringe=1.-smoothstep(.43,.64,mass);
			vec3 scatter=mix(low,bright,.88*light+.12*(1.-t))*(.91+.26*fringe);
			energy+=scatter*transmittance*(1.-transmission);
			transmittance*=transmission;
			if (transmittance<.014) break;
		}
		float alpha=1.-transmittance;
		vec3 albedo=energy/max(.001,alpha);
		vec3 haze=mix(low,sky,.743+.26*large);
		albedo=mix(haze,albedo,phase*.83+.17);
		float ridge=smoothstep(685.,924.,ground);
		// The far skyline disappears into the luminous rim, including views
		// at the two points in the course where the car is upside down.
		float fade=max(ridge,near_edge);
		albedo=mix(albedo,haze,fade*(1.-alpha*.67));
		ALBEDO=albedo;
		ALPHA=max(alpha,fade)*(1.-smoothstep(1285.,1570.,range_m));
	}
}
