shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled;
void vertex(){
	vec3 p=MODEL_MATRIX[3].xyz;
	vec3 back=normalize(CAMERA_POSITION_WORLD-p);
	vec3 dir=normalize(MODEL_MATRIX[2].xyz);
	vec3 side=normalize(cross(dir,back)+vec3(.00001));
	float size=INSTANCE_CUSTOM.y;
	float decay=1.-smoothstep(.0,.91,INSTANCE_CUSTOM.x);
	float length_m=.041+(.084+size*.462)*decay;
	vec3 world=p+dir*(VERTEX.y*length_m)+side*((.027+.026*size)*VERTEX.x);
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(world,1.);
}

void fragment(){
	float span=abs(UV.x*2.-1.);
	float flash=1.-smoothstep(.18,.991,span);
	float line=1.-smoothstep(.14,.945,UV.y);
	ALBEDO=COLOR.rgb;
	ALPHA=COLOR.a*line*flash;
}
