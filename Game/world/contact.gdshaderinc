// Contact shadows use the four measured wheel positions and the oriented
// chassis. Apply in deck coordinates so glass, seams and pads agree.
uniform int contact_count = 0;
// In time trials a passing ghost leaves no opaque shadow. Zero indicates
// a missing/airborne car, positive numbers index the packed footprint list.
uniform ivec4 contact_by_seat = ivec4(-1);
uniform vec4 positions[6];
uniform vec4 axles[6];
uniform vec4 normals[6];
uniform vec4 wheel_centers[6];
uniform vec2 widths[6];

float shade_at(vec3 p, uint views) {
	int first=0;
	int end=contact_count;
	if (contact_by_seat.x>=0) {
		end=(views & 2u)!=0u ? contact_by_seat.x :
			((views & 4u)!=0u ? contact_by_seat.y : ((views & 8u)!=0u ? contact_by_seat.z : contact_by_seat.w));
		first=max(0,end-1);
	}
	float opacity=0.;
	for (int i=first;i<end;++i) {
		vec3 rel=p-positions[i].xyz;
		if (dot(rel,rel)>26.) continue;
		vec3 side=axles[i].xyz;
		vec3 up=normals[i].xyz;
		float y=abs(dot(up,rel));
		float u=abs(dot(side,rel));
		float v=dot(cross(side,up),rel);
		vec2 ext=vec2(positions[i].w,v>0.?axles[i].w:normals[i].w);
		vec2 delta=abs(vec2(u,v))-ext;
		vec2 soft=max(delta+vec2(.21,.426),vec2(0.));
		float umbra=exp(-3.31*dot(soft,soft));
		float bleed=exp(-.587*dot(soft,soft));
		vec4 rims=wheel_centers[i];
		vec2 tire=vec2(u,abs(v))-(v>0.?rims.yw:rims.xz);
		float half_tire=.5*(v>0.?widths[i].y:widths[i].x);
		float edge=max(0.,abs(tire.x)-.76*half_tire);
		float touch=exp(-56.*edge*edge-13.*tire.y*tire.y);
		float spread=exp(-5.4*dot(tire,tire));
		float layer=min(.907,.417*umbra+.269*bleed+.257*spread+.451*touch);
		opacity=max(opacity,layer*(1.-smoothstep(.26,1.08,y)));
	}
	return opacity;
}
