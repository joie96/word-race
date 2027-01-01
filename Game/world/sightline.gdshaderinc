// Each column is one rendered eye (world xyz, projected distance to the
// car). A spectator may be following a player from a different mount.
global uniform mat4 chase_eyes;

bool blocks_car(vec3 p, vec3 eye, vec2 pixel, bool deck) {
	float z=-p.z;
	if(z>18.) return false;
	float reach=0.;
	for(int i=0;i<4;i++){
		vec4 entry=chase_eyes[i];
		vec3 v=entry.xyz-eye;
		if(entry.w>2. && dot(v,v)<.0004){
			reach=entry.w;
			break;
		}
	}
	if(z>=reach) return false;
	float k=z/reach;
	vec2 off=vec2(p.x,p.y+.159*z);
	// The lower edge trails just above the contact patch. Preserve
	// the asphalt below the rear bumper, even with a short boom.
	float h=deck ? .12+k*mix(1.86,.68,smoothstep(.66,.88,k)) : 1.58;
	float width=deck ? 1.41*k+.38 : 2.01;
	vec2 dist=off/vec2(width,off.y<0.?h:1.84*k+.53);
	dist*=dist;
	float radius=max(dist.x,dist.y)+.24*min(dist.x,dist.y);
	float fade=smoothstep(.949,1.,k);
	float cover=1.-smoothstep(.65,1.14,radius);
	// For large scenery close to the eye carry the cut to the sides.
	if(!deck) cover=max(cover,1.-smoothstep(.50,.73,k));
	cover*=1.-fade;
	if(cover<=0.) return false;
	float noise=fract(52.982*fract(dot(floor(pixel),vec2(.06711056,.00583715))));
	return cover>noise;
}
