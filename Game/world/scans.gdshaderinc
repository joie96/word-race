#ifndef SCANS_INCLUDED
#define SCANS_INCLUDED
// The three corners of an equilateral triangle each select a different
// region of a CC0 scan. Neighbours share two corners so their limits
// agree. Keep the same offsets and blend weights for all PBR channels.
vec2 scan_shift(vec2 key){
	vec3 v=fract(key.xyx*vec3(.1031,.1030,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.xx+v.yz)*v.zy);
}

// Reverse the occasional side of a joint, including its light response.
// Horizontal wind and water scans can opt to keep their single bearing.
vec3 scan_corner(vec2 index,float w,bool reflect_x){
	vec2 delta=scan_shift(index);
	float side=(reflect_x && fract(delta.x+delta.y)<.5)?-1.:1.;
	return vec3(delta,w*side);
}

mat3 scan_area(vec2 uv,bool reflect_x){
	vec2 grid=vec2(uv.x-.57735027*uv.y,1.15470054*uv.y)*1.48;
	vec2 cell=floor(grid);
	vec2 local=fract(grid);
	float upper=step(1.,local.x+local.y);
	vec3 w=vec3(abs(1.-local.x-local.y),mix(local,1.-local.yx,upper));
	w=max(vec3(.0),w-.079);
	w*=w;
	w/=dot(w,vec3(1.));
	return mat3(scan_corner(cell+upper,w.x,reflect_x),
				scan_corner(cell+vec2(1.,0.),w.y,reflect_x),
				scan_corner(cell+vec2(0.,1.),w.z,reflect_x));
}

// Using the derivatives of the continuous coordinates prevents visible
// seams from the discontinuity of the *offset*, even in oblique views.
void scan_plane(sampler2D sample_pigment,sampler2D sample_finish,sampler2D sample_relief,
				vec2 uv,vec2 dx,vec2 dy,bool reflect_x,out vec3 sample_albedo,out vec3 sample_arm,out vec2 sample_slope){
	mat3 site=scan_area(uv,reflect_x);
	sample_albedo=vec3(0.);
	sample_arm=vec3(0.);
	sample_slope=vec2(0.);
	float variance=0.;
	for(int j=0;j<3;j++){
		vec2 offset=site[j].xy;
		float w=abs(site[j].z);
		if(w<=.00001)continue;
		// Different size and grain direction in each patch. Directional
		// scans (currents, wind ripples) retain their dominant heading.
		float tilt=(offset.y-.5)*(reflect_x?.76:.43);
		vec2 axis=vec2(1.,tilt)*inversesqrt(1.+tilt*tilt);
		mat2 basis=mat2(axis*sign(site[j].z),vec2(-axis.y,axis.x));
		float ratio=.782+.468*fract(offset.x*4.131+offset.y*2.013);
		mat2 chart=basis*ratio;
		vec2 at=chart*uv+offset;
		vec2 du=chart*dx;
		vec2 dv=chart*dy;
		sample_albedo+=textureGrad(sample_pigment,at,du,dv).rgb*w;
		sample_arm+=textureGrad(sample_finish,at,du,dv).rgb*w;
		sample_slope+=transpose(basis)*(textureGrad(sample_relief,at,du,dv).rg*2.-1.)*w;
		variance+=w*w;
	}
	// Bounded gain for the relief lost when patches overlap.
	sample_slope*=inversesqrt(.22+.78*variance);
}

// chart.y already points downwards on the two wall projections. Supply
// unnormalised weights to reserve part of the top projection for soil.
// Fetch only the planes a face can see. Compute all derivatives first.
void scan_stone(sampler2D sample_pigment,sampler2D sample_finish,sampler2D sample_relief,
				vec3 sample_chart,vec3 w,out vec3 sample_albedo,out vec3 sample_arm,out vec3 gradient){
	vec3 dx=dFdx(sample_chart);
	vec3 dy=dFdy(sample_chart);
	vec3 sample_stone;
	vec3 patina;
	vec2 sample_slope;
	sample_albedo=vec3(0.);
	sample_arm=vec3(0.);
	gradient=vec3(0.);
	if(w.x>.001){
		scan_plane(sample_pigment,sample_finish,sample_relief,sample_chart.zy,dx.zy,dy.zy,true,sample_stone,patina,sample_slope);
		sample_albedo+=sample_stone*w.x;
		sample_arm+=patina*w.x;
		gradient.zy+=sample_slope*w.x;
	}
	if(w.y>.001){
		scan_plane(sample_pigment,sample_finish,sample_relief,sample_chart.xz,dx.xz,dy.xz,true,sample_stone,patina,sample_slope);
		sample_albedo+=sample_stone*w.y;
		sample_arm+=patina*w.y;
		gradient.xz+=sample_slope*vec2(1.,-1.)*w.y;
	}
	if(w.z>.001){
		scan_plane(sample_pigment,sample_finish,sample_relief,sample_chart.xy,dx.xy,dy.xy,true,sample_stone,patina,sample_slope);
		sample_albedo+=sample_stone*w.z;
		sample_arm+=patina*w.z;
		gradient.xy+=sample_slope*w.z;
	}
}
#endif
