shader_type spatial;
render_mode cull_front, unshaded, depth_draw_never, depth_test_disabled, fog_disabled;

// The rasterized back of the box gives the exact exit. Clip the integration
// against the opaque depth of this camera, including cars and the steel frame.
// The transparent deck and its scratches are drawn over this layer afterwards.
uniform sampler2D opaque : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler3D atmosphere : repeat_disable, filter_linear;
uniform vec3 extent;
uniform vec2 clearance;
uniform int steps = 20;
uniform float wind = 0.;
uniform bool morning;
uniform bool electric;

varying flat vec3 eye;
varying vec3 face;

void vertex(){
	face=VERTEX;
	eye=transpose(mat3(MODEL_MATRIX))*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
}

void fragment(){
	vec3 ray=normalize(face-eye);
	vec3 near_corner=-sign(ray)*extent;
	vec3 t0=(near_corner-eye)/mix(ray,vec3(.000001),lessThan(abs(ray),vec3(.000001)));
	t0=mix(t0,vec3(-10000.),lessThan(abs(ray),vec3(.000001)));
	float enter=max(max(t0.x,t0.y),max(.0,t0.z));
	float z=texture(opaque,SCREEN_UV).r;
	vec4 p_view=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z,1.);
	float solid=length(p_view.xyz)/max(.000001,p_view.w);
	float exit_t=min(solid,length(face-eye));
	if(exit_t<=enter+.01 || enter>=1160.) discard;
	// Clip the ray to a finite shell. The interior tapers from the entry
	// to the exit. A cylindrical gap left large, regularly spaced bands
	// along glancing rays at the wide end of the storm.
	float axial=extent.z-19.;
	float slope=(clearance.y-clearance.x)*.5/axial;
	float inner=.5*(clearance.x+clearance.y)+slope*eye.z-(7.55+19.*abs(slope));
	float radial=dot(ray.xy,ray.xy);
	float lateral=dot(ray.xy,eye.xy);
	float distance2=dot(eye.xy,eye.xy);
	float outer=max(clearance.x,clearance.y)+38.5;
	float det=lateral*lateral-radial*(distance2-outer*outer);
	if(det<.0)discard;
	if(radial>.000001){
		float d=sqrt(max(.0,det));
		enter=max(enter,(-lateral-d)/radial);
		exit_t=min(exit_t,(-lateral+d)/radial);
	}
	float k=ray.z*slope;
	float a=radial-k*k;
	float b=lateral-k*inner;
	float c=distance2-inner*inner;
	float disc=b*b-a*c;
	float before=exit_t-enter;
	float skip=0.;
	if(before<=.0)discard;
	if(disc>.0 && a>.000001){
		float d=sqrt(disc);
		float first=clamp((-b-d)/a,enter,exit_t);
		float last=clamp((-b+d)/a,enter,exit_t);
		skip=last-first;
		before=first-enter;
	} else if(a<=.000001 && (a*enter+2.*b)*enter+c<.0 && (a*exit_t+2.*b)*exit_t+c<.0){
		discard;
	}
	float interval=exit_t-enter-skip;
	if(interval<.04 || enter>=1160.) discard;
	// Do not take a full tunnel's worth of samples along a clipped
	// sliver. Keep at least one per metre even on the thinnest rim
	// until the configured high-density ray budget is reached.
	int count=clamp(int(ceil(interval*1.12)),min(steps,8),steps);
	// Spend most of the samples on the first illuminated folds, where an
	// error in transmittance would affect the entire ray behind them.
	float jitter=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
	float stride=interval/float(count);
	float linear=min(stride,1.56);
	float bend=(stride-linear)/float(count);
	float trans=1.;
	vec3 sum=vec3(.0);
	vec3 trough=morning?vec3(.042,.091,.171):vec3(.024,.043,.124);
	vec3 daylight=morning?vec3(1.18,1.28,1.53):vec3(.921,1.051,1.33);
	vec3 sunlight=morning?vec3(.46,.312,.238):vec3(.282,.203,.158);
	// A gentle drift around the flight path. Movement is in world
	// coordinates and stays in sync across the four cameras.
	vec3 erosion=vec3(.018*sin(wind*.319),.052*cos(wind*.41),1.41*sin(wind*.81));
	vec3 to_uv=.5/extent;
	for(int i=0;i<count;i++){
		float s=float(i)+.126+jitter*.748;
		float u=s*(linear+s*bend);
		float t=enter+u+step(before,u)*skip;
		vec3 p=eye+ray*t;
		vec3 eddy=vec3(-p.y,p.x,0.)*(erosion.x+erosion.y*clamp(p.z/axial,-1.,1.));
		eddy.z=erosion.z;
		vec4 bank=textureLod(atmosphere,.5+(p+eddy)*to_uv,0.);
		if(bank.r<.002)continue;
		float step_s=linear+(2.*float(i)+1.)*bend;
		float transmission=exp(-bank.r*.234*min(11.,step_s));
		float sky=clamp(.5+p.y*.008,.0,1.);
		float light=clamp(.827*bank.g+.183*bank.b,.0,1.);
		float fill=.024+.046*sky+light*light*(.734+.446*sky);
		vec3 mass=mix(trough,daylight,min(fill,1.))+sunlight*bank.a*bank.a;
		if(electric){
			float bay=(p.z+axial-(morning?17.:54.))/(morning?43.4:43.7);
			float cell=floor(bay+.5);
			float discharge=fract(wind*.337+cell*.27);
			float pulse=smoothstep(.01,.076,discharge)*(1.-smoothstep(.094,.23,discharge));
			float side=smoothstep(-.4,.74,(mod(cell,2.)*2.-1.)*p.x/clearance.y);
			mass+=vec3(.269,.483,1.14)*pulse*side*(1.-smoothstep(.01,.5,abs(bay-cell)));
		}
		sum+=mass*(1.-transmission)*trans;
		trans*=transmission;
		if(trans<.011)break;
	}
	float a_cloud=1.-trans;
	vec3 lit=sum/max(a_cloud,.001);
	vec3 haze=morning?vec3(.932,1.031,1.209):vec3(.736,.937,1.21);
	ALBEDO=mix(lit,haze,smoothstep(263.,821.,enter)*.59);
	ALPHA=a_cloud*(1.-smoothstep(904.,1160.,enter));
}
