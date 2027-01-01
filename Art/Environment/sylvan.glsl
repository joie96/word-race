#version 450
// Two scales of stylised foliage relief. A cluster of flat needles or
// palmate leaves has a lifted midrib, an exposed tip and a shaded base.
// Store the slopes in RG, value in B and young growth in A.
layout(local_size_x=8,local_size_y=8) in;
layout(set=0,binding=0,std430) writeonly buffer Sheet { uint pixels[]; };
layout(push_constant,std430) uniform Push { ivec4 region; };
const float tau=6.28318530718;

vec3 jitter(vec2 id){
	vec3 z=fract((id.xyx+9.36)*vec3(.11369,.13787,.12437));
	z+=dot(z,z.yzx+19.19);
	return fract((z.xxy+z.yzz)*z.zyx);
}

vec4 foliage(vec2 uv,bool maple){
	vec4 result=vec4(.5,.5,.18,.25);
	float height=-20.;
	// Three interleaved rows give the mould an unbroken backdrop, including
	// at the tile boundaries. Blades in a branch share a twist and a tint.
	for(int layer=0;layer<3;layer++){
		float count=(maple?13.:16.)+float(layer)*4.;
		vec2 p=uv*count+float(layer)*vec2(.727,.516);
		vec2 cell=floor(p);
		for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
			vec2 at=cell+vec2(i,j);
			vec2 ij=mod(at,count);
			vec3 rnd=jitter(ij+31.*float(layer));
			vec3 spin=jitter(ij+18.*float(layer)+8.);
			vec2 delta=p-at-.5-.52*(rnd.xy-.5);
			float len=length(delta);
			if(len>1.16)continue;
			float a=spin.y*tau;
			vec2 stem=vec2(cos(a),sin(a));
			float bend=.27*(spin.x-.5);
			float ratio=.78+.23*rnd.z;
			float order=.48*float(layer)+.42*spin.z;
			int n=maple?2:5;
			for(int k=-n;k<=n;k++){
				float t=float(k)/float(n);
				float phase=a+1.05*t+.15*sin(spin.x*47.+float(k)*13.);
				vec2 dir=vec2(cos(phase),sin(phase));
				vec2 side=vec2(-dir.y,dir.x);
				float tip=ratio*(1.-abs(t)*.335);
				vec2 local=delta-stem*(.092+.341*(1.-abs(t))-.27);
				float h=dot(local,dir)/tip;
				if(h<0. || h>1.)continue;
				float w=(maple?.214:.052)*(.89+.25*rnd.x);
				float rib=dot(local,side)-bend*h*h-.053*t;
				float fan=sqrt(max(.0,4.*h*(1.-h)));
				float x=rib/(w*(.089+fan)*mix(1.,.51,h));
				float rim=maple?.059*sin(69.*h+abs(t)*1.3):.0;
				if(abs(x)>1.+rim)continue;
				float score=order+.324*h-.078*x*x+.016*float(k);
				if(score<height)continue;
				height=score;
				float spine=exp(-abs(x)*16.);
				float groove=sin(h*61.-abs(x)*3.)*.5+.5;
				float lustre=.29+.346*h+.162*spin.x+.093*groove+.13*spine-.146*x*x;
				float grad=maple?.131*x+.093*sign(x):.252*x;
				vec2 slope=side*(grad+.082*groove)+dir*(.178*(h-.416)+bend);
				result=vec4(.5+slope,lustre,clamp(.171+.544*rnd.y+.286*h,0.,1.));
			}
		}
	}
	return result;
}

void main(){
	ivec2 pixel=ivec2(gl_GlobalInvocationID.xy);
	vec2 uv=(vec2(pixel+ivec2(0,region.z))+.5)/vec2(region.xy);
	vec2 quarter=.25/vec2(region.xy);
	vec4 pine=vec4(0.),maple=vec4(0.);
	for(int a=-1;a<=1;a+=2)for(int b=-1;b<=1;b+=2){
		vec2 sub=uv+quarter*vec2(a,b);
		pine+=foliage(sub,false);
		maple+=foliage(sub,true);
	}
	int i=pixel.x+pixel.y*region.x;
	pixels[i]=packUnorm4x8(pine*.25);
	pixels[i+region.w*region.x]=packUnorm4x8(maple*.25);
}
