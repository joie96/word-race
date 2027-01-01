shader_type sky;
// Broad overhead softboxes and a photographic sweep. The bright rectangular
// sources are sampled only by the clear coat and polished metal.
void sky() {
	vec3 v=EYEDIR;
	if (AT_CUBEMAP_PASS) {
		float horizon=exp(-abs(v.y-.03)*10.);
		vec3 base=vec3(.008,.015,.038)+vec3(.096,.153,.232)*horizon;
		vec2 p=v.xz/max(v.y,.001);
		vec2 q=abs(p);
		float strip=(1.-smoothstep(.085,.14,abs(q.x-1.11)))*(1.-smoothstep(1.63,1.87,q.y));
		float key=(1.-smoothstep(.36,.411,abs(p.x+.33)))*(1.-smoothstep(.78,.89,abs(p.y-.52)));
		float fill=(1.-smoothstep(.075,.12,abs(p.y+.81)))*(1.-smoothstep(.72,.79,q.x));
		float narrow=(1.-smoothstep(.053,.081,abs(p.y+.64)))*(1.-smoothstep(.72,.79,q.x));
		base+=vec3(.92,.958,1.)*(strip*2.83+key*1.98+(fill+narrow)*2.34);
		base+=vec3(.28,.65,1.)*pow(max(0.,dot(v,normalize(vec3(.62,.27,-.78)))),38.)*.44;
		base+=vec3(1.,.51,.19)*pow(max(0.,dot(v,normalize(vec3(-.72,.27,.68)))),54.)*.58;
		COLOR=base;
	} else {
		vec2 p = vec2(v.x,v.y)/max(-v.z,.001);
		vec2 q=p-vec2(.222,-.225);
		vec3 base=vec3(.0051,.013,.028);
		base+=vec3(.061,.144,.254)*exp(-dot(q*q,vec2(4.,24.)));
		base+=vec3(.036,.105,.177)*exp(-dot(q*q,vec2(1.7,16.)));
		float band=p.y+.058-.045*p.x;
		float glow=exp(-abs(p.x-.18)*4.3);
		base+=vec3(.076,.124,.151)*glow*(exp(-abs(band)*246.)+.29*exp(-abs(band+.006)*73.));
		base+=vec3(.013,.041,.087)*exp(-abs(q.y-.49)*18.);
		float blip=p.y+.254+.064*p.x;
		base+=vec3(.135,.189,.246)*exp(-abs(blip)*65.)*exp(-abs(p.x-.63)*18.);
		base+=vec3(.068,.109,.131)*exp(-abs(blip)*41.)*exp(-abs(p.x-.011)*14.);
		COLOR=base;
	}
}
