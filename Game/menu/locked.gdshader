shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never;

// Only applied to the selected showroom rig. Keep the actual studio
// reflections, decals, tyres and surface roughness in the silver preview.
uniform sampler2D studio : hint_screen_texture, filter_linear, repeat_disable;

void fragment() {
	vec3 paint = textureLod(studio, SCREEN_UV, 0.0).rgb;
	float luminance = dot(paint, vec3(0.2126, 0.7152, 0.0722));
	ALBEDO = vec3(0.86, 0.91, 0.98) * (0.008 + 0.76 * luminance);
	ALPHA = 1.0;
}
