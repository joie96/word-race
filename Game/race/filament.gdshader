shader_type spatial;
render_mode blend_add,depth_draw_never,shadows_disabled,cull_disabled,unshaded,fog_disabled;
uniform vec3 spectrum : source_color;
uniform float stop = 0.;
uniform float spacing = .6;
uniform bool projector = false;
varying float distance_m;
varying float alignment;

void vertex() {
	// Keep the centres on the sockets and aim each optical bloom at the
	// current viewport. A look back on one screen has no effect on others.
	float sign_x = VERTEX.x>0. ? 1. : -1.;
	vec3 centre = (MODELVIEW_MATRIX*vec4(sign_x*spacing,0.,0.,1.)).xyz;
	vec3 dir = normalize(MODELVIEW_MATRIX[2].xyz)*(projector?-1.:1.);
	distance_m = length(centre);
	alignment = dot(normalize(-centre),dir);
	float above = smoothstep(13.,47.,distance_m);
	float factor = (projector?1.18:.898)*(1.+.38*stop+above*(projector?1.3:2.27));
	vec2 offset = (UV-.5)*vec2(1.13,-1.)*factor;
	centre.xy+=offset;
	// Just enough bias to clear the rounded lens surround.
	centre.z+=.017;
	POSITION = PROJECTION_MATRIX*vec4(centre,1.);
}

void fragment() {
	vec2 uv=UV*2.-1.;
	float d2=dot(uv,uv);
	float d=sqrt(d2);
	float close=smoothstep(.72,4.,distance_m);
	float fade=close*smoothstep(.015,.87,alignment)*(1.-smoothstep(122.,182.,distance_m));
	vec3 hue=mix(spectrum,vec3(1.,.017,.003),stop*.994);
	float core=exp(-186.*d2);
	float bloom=exp(-d*6.92);
	float tail=1.-smoothstep(.42,.91,d);
	vec2 p=abs(vec2(dot(uv,vec2(.945,-.327)),dot(uv,vec2(.327,.945))));
	float rays=exp(-p.x*41.-p.y*4.6)+exp(-p.y*85.-p.x*3.94);
	float streak=exp(-abs(uv.y)*96.-abs(uv.x)*3.1);
	float dust=(.32*rays+.16*streak)*(.7+smoothstep(13.,37.,distance_m));
	float signal=smoothstep(12.,44.,distance_m);
	vec3 emission=hue*(core*(1.131+1.54*signal)+bloom*(1.18+.93*signal)+dust)+vec3(.39,.399,.53)*core*core;
	ALBEDO=emission;
	ALPHA=tail*fade*(.53+.47*stop+smoothstep(16.,40.,distance_m)*.39)*(projector?.48:.93);
}
