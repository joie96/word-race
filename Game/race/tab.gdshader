shader_type spatial;
// Screen-printed team plaque below the rear lamps. Reuse the printed number
// from this particular car, including the two special editions.
uniform sampler2D transfer : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D logo : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
void fragment() {
	vec2 badge_uv = vec2(.5)+(UV-vec2(.259,.5))*vec2(2.52,1.12);
	vec4 glyph = texture(logo,badge_uv);
	vec2 ink_uv = vec2(.338,.5)+(UV-vec2(.679,.5))*vec2(.549,.677);
	vec4 emblem = texture(transfer,ink_uv);
	float edge = max(abs(UV.x-.5)*.8,abs(UV.y-.5));
	vec3 base = vec3(.005,.010,.018);
	vec3 type = mix(base,emblem.rgb,emblem.a*step(.495,UV.x)*(1.-step(.879,UV.x)));
	vec3 col = mix(type,glyph.rgb,glyph.a*(1.-step(.499,max(abs(badge_uv.x-.5),abs(badge_uv.y-.5)))));
	float gloss = 1.-smoothstep(.0,.034,abs(edge-.45));
	ALBEDO = col+vec3(.16,.18,.2)*gloss;
	METALLIC = .29;
	ROUGHNESS = .31;
	CLEARCOAT = .43;
	CLEARCOAT_ROUGHNESS = .179;
	EMISSION = col*.42;
}
