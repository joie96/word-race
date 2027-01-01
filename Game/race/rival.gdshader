shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color;
uniform vec4 opacity;

void fragment() {
	uint seats = CAMERA_VISIBLE_LAYERS & 30u;
	float visible = (seats & 2u) != 0u ? opacity.x :
		((seats & 4u) != 0u ? opacity.y : ((seats & 8u) != 0u ? opacity.z : opacity.w));
	float rim = pow(1.0 - clamp(dot(NORMAL,VIEW),0.0,1.0),2.0);
	float scan = 0.79 + 0.21 * sin(FRAGCOORD.y * 1.57);
	ALBEDO = tint.rgb * (0.82 + rim);
	ALPHA = visible * scan * (0.12 + 0.45 * rim);
}
