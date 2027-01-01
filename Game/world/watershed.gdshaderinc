#ifndef SURVEY_INCLUDED
#define SURVEY_INCLUDED
// Row-major elevation survey. Red is accumulated drainage, green
// exposure, blue bedrock composition, alpha fine break-up and talus.
uniform sampler2D survey_field : repeat_disable,filter_linear_mipmap;
uniform vec4 survey_frame = vec4(0.);

vec4 survey_at(vec2 p){
	if(survey_frame.w<=.0)return vec4(.5);
	return texture(survey_field,(p-survey_frame.xy)*survey_frame.w+survey_frame.z);
}

// Break the repeated, hand-painted strata into outcrops. Cells share
// their boundary contributors. Every sample rotates its slope together
// with its relief, and keeps its derivatives through grid crossings.
vec4 schist(sampler2D maps,vec2 uv,vec2 dx,vec2 dy,bool top){
	vec2 key=uv*vec2(1.02,1.36);
	vec2 grid=vec2(key.x-.57735027*key.y,1.15470054*key.y);
	vec2 origin=floor(grid);
	vec2 f=fract(grid);
	float hi=step(1.,f.x+f.y);
	vec3 w=vec3(abs(1.-f.x-f.y),mix(f,1.-f.yx,hi));
	w=max(vec3(.0),w-.065);
	w=w*w;
	w/=dot(w,vec3(1.));
	vec4 pigment=vec4(0.);
	for(int k=0;k<3;k++){
		if(w[k]<=.00001)continue;
		vec2 id=origin+(k==0?vec2(hi):(k==1?vec2(1.,0.):vec2(0.,1.)));
		vec3 hash=fract(id.xyx*vec3(.1031,.103,.0973)+vec3(.13,.21,.173));
		hash+=dot(hash,hash.yzx+33.33);
		vec3 rnd=fract((hash.xxy+hash.yxx)*hash.zyx);
		vec2 axis=normalize(vec2(1.,(rnd.y-.5)*(top?2.54:.44)));
		float flip=rnd.x<.5?-1.:1.;
		mat2 rot=mat2(axis*flip,vec2(-axis.y,axis.x));
		mat2 scale=rot*(.76+.55*rnd.z);
		vec4 grain=textureGrad(maps,scale*uv+rnd.xy,scale*dx,scale*dy);
		grain.rg=transpose(rot)*(grain.rg-.5);
		pigment+=grain*w[k];
	}
	float compensate=inversesqrt(.33+.67*dot(w,w));
	return vec4(.5+pigment.xy*compensate,.5+(pigment.zw-.5)*(.51+.49*compensate));
}

void fissures(sampler2D maps,vec3 uv,vec3 weights,out vec4 x,out vec4 y,out vec4 z){
	vec3 dx=dFdx(uv);
	vec3 dy=dFdy(uv);
	x=vec4(.5);
	y=vec4(.5);
	z=vec4(.5);
	if(weights.x>.002)x=schist(maps,uv.zy,dx.zy,dy.zy,false);
	if(weights.y>.002)y=schist(maps,uv.xz,dx.xz,dy.xz,true);
	if(weights.z>.002)z=schist(maps,uv.xy,dx.xy,dy.xy,false);
}
#endif
