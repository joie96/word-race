// The shore and the floating plants share the same moving surface.
// PlaneMesh has even counts, centred on the water pivot. Every quad
// runs along the same diagonal, from (1,0) to (0,1).
float pond_ripple(vec2 p,float tick){
	return .072*sin(1.09*tick+dot(p,vec2(.13,.21)))+.048*cos(1.61*tick+dot(p,vec2(.22,-.34)));
}

float pond_height(vec2 p,float tick,vec4 grid,vec2 axis){
	mat2 basis=mat2(vec2(axis.y,-axis.x),axis);
	vec2 uv=transpose(basis)*(p-grid.xy)/grid.zw;
	vec2 cell=floor(uv);
	vec2 f=uv-cell;
	float flank=1.;
	if(f.x+f.y>1.){
		cell+=1.;
		flank=-1.;
		f=1.-f;
	}
	vec2 a=grid.xy+basis*(cell*grid.zw);
	vec2 b=a+flank*basis[0]*grid.z;
	vec2 c=a+flank*basis[1]*grid.w;
	return (1.-f.x-f.y)*pond_ripple(a,tick)+f.x*pond_ripple(b,tick)+f.y*pond_ripple(c,tick);
}
