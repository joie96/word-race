shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Use a separate pass per 3D viewport before drawing any player interface.
uniform sampler2D frame : hint_screen_texture, filter_linear, repeat_disable;
uniform float strength : hint_range(0.,1.) = 0.;

uniform vec3 airflow = vec3(0.0);

// Short, tapered slipstream filaments. Parameterise the two edges by
// slope so the tips travel along the perspective rays without atan().
vec3 wind_rays(vec2 ray, float rim) {
	float x = max(abs(ray.x),0.01);
	float line = ray.y/x*47.0 + (ray.x<0.0 ? 231.0 : 14.0);
	float id = floor(line);
	float phase = fract(id*0.1031);
	phase *= phase+33.33;
	phase *= phase+phase;
	float seed = fract(phase);
	float slow = fract(phase*1.77);
	float run = fract(airflow.z*(1.75+slow*1.5)+seed*13.74);
	float tip = 0.121+run*0.611;
	float len = 0.072+seed*0.15;
	float dist = (tip-x)/len;
	float body = smoothstep(-0.027,0.07,dist)*(1.0-smoothstep(0.08,1.0,dist));
	float stripe = abs(fract(line)-(0.21+slow*0.58));
	float blur = clamp(fwidth(line)*0.63,0.016,0.28);
	float radius = (0.014+0.07*seed)*(1.0-0.8*clamp(dist,0.0,1.0));
	float power = 1.0-smoothstep(max(0.0,radius-blur),radius+blur,stripe);
	power *= radius/max(blur,radius);
	power += 0.09*(1.0-smoothstep(0.04,0.37,stripe));
	vec3 hue = mix(vec3(0.59,0.87,1.0),vec3(1.0,0.84,0.48),airflow.y);
	return hue*rim*power*body*airflow.x*(0.25+seed*0.62);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 ray = uv-vec2(.5,.46);
	float radius = length(ray*vec2(1.,.57));
	float rim = smoothstep(.185,.53,radius);
	vec3 rgb = textureLod(frame,uv,0.).rgb;
	if (rim>.001) {
		// Inset the samples. No part of a neighbouring split is ever sampled.
		// The road streams past much faster than the horizon. Keep
		// the boost streaks along the road and taper them toward the sky.
		float drift=mix(.374,1.,smoothstep(.18,.79,uv.y));
		vec2 trail = ray*(.024*strength*rim*drift);
		vec3 streak = vec3(0.);
		for(int i=1;i<=8;i++) {
			float weight = float(9-i);
			streak += textureLod(frame,uv-trail*float(i)*.125,0.).rgb*weight;
		}
		rgb = mix(rgb,streak/36.,(.43+.46*drift)*rim);
		rgb *= 1.-rim*strength*.061;
		if (airflow.x>0.008) rgb += wind_rays(ray,rim);
	}
	COLOR = vec4(rgb,1.);
}
