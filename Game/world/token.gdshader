shader_type spatial;
// Turn each floating hoop about its standing axis. The tint identifies rings
// earned on earlier podiums without changing their shape or collision volume.
uniform bool banked = false;
uniform float time = 0.;
uniform float sight = 780.;
uniform vec4 eyes[4];
varying vec3 local;
varying float phase;
varying float far_rim;
void vertex() {
	local = VERTEX;
	// Hold a readable thickness when the tube projects to less than two
	// pixels. Leave the centreline and the close-up torus untouched.
	float depth=-(VIEW_MATRIX*MODEL_MATRIX[3]).z;
	far_rim=smoothstep(24.,98.,depth);
	vec3 path=normalize(vec3(local.x,0.,local.z))*.9125;
	VERTEX=path+(local-path)*(1.+.84*far_rim);
	phase = dot(MODEL_MATRIX[3].xz,vec2(.022,.014));
	// Subpixel hoops should not blink as they turn edge-on. Phase out
	// motion and projected area across the distance fade, independently
	// for each eye. This avoids the renderer's last quantised alpha step.
	float range_m=length(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
	float spin = sin(time*2.9+phase)*mix(1.03,.33,smoothstep(165.,460.,range_m));
	float c = cos(spin), s = sin(spin);
	mat2 turn = mat2(vec2(c,s),vec2(-s,c));
	VERTEX.xy = turn*VERTEX.xy;
	NORMAL.xy = turn*NORMAL.xy;
	VERTEX.z += sin(time*4.3+phase)*.077;
	// Shrink the approaching hoop before it reaches the chassis. In a roll
	// the floor can face the camera. Testing the centre after projecting
	// into this view avoids touching pickups on any other split screen.
	float cutoff=4.;
	for(int i=0;i<4;i++) {
		vec3 delta=eyes[i].xyz-CAMERA_POSITION_WORLD;
		if(eyes[i].w>0. && dot(delta,delta)<.0004) {
			cutoff=eyes[i].w;
			break;
		}
	}
	VERTEX*=smoothstep(cutoff+.48,cutoff+2.35,depth);
	VERTEX*=1.-smoothstep(.87*sight,1.204*sight,range_m);
}

void fragment() {
	float a = atan(local.x,local.z);
	float rim = abs(length(local.xz)-.9125)*8.16;
	float glint = pow(max(0.,cos(a*2.-time*4.8+phase)),14.);
	float core = 1.-smoothstep(.17,.55,rim);
	float bevel = smoothstep(.7,.82,rim)*(1.-smoothstep(.85,1.,rim));
	float etch = smoothstep(.69,.75,cos(a*24.-time*1.2));
	vec3 alloy = banked ? vec3(.38,.57,.84) : vec3(.94,.33,.007);
	vec3 filament = banked ? vec3(.55,.93,1.) : vec3(1.,.73,.115);
	float edge=smoothstep(.86,.99,rim);
	ALBEDO = alloy*(.62+bevel*.38)*(1.-edge*.62);
	METALLIC = .68;
	ROUGHNESS = .18+.19*etch;
	EMISSION = (alloy*.94 + filament*(core*1.56+bevel*.8+glint*3.1+etch*.18))*(banked?.61:1.);
	EMISSION=(EMISSION+far_rim*filament*1.52)*(1.-.86*edge);
}
