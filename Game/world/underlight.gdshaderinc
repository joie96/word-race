// Match the existing moving light on the rocks and sandy bottom. Sample
// in world space so the ray crosses a band of light as it beats its wings.
uniform sampler2D water_pattern : repeat_enable, filter_linear_mipmap;
float water_rays(vec3 p,float clock){
	vec2 at=p.xz*.023+p.y*vec2(.007,-.009);
	vec4 wave=texture(water_pattern,at+clock*.0036);
	float sparkle=texture(water_pattern,at.yx*.72-clock*.0053+.043*(wave.xy-.5)).b;
	return smoothstep(.47,1.12,wave.b+sparkle);
}
