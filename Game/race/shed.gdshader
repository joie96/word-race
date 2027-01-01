shader_type particles;
render_mode disable_force, disable_velocity;

// One short-lived world-space simulation per car. Retain the instantaneous
// contact plane for the life of each particle when a bank rotates away.
uniform bool spark = false;
uniform vec2 axle;
uniform float tread = .21;
uniform vec2 away;
uniform float thrust = .5;
uniform float road_speed = 0.;

vec4 random4(float x) {
	vec4 p=fract(x*vec4(.1031,.11369,.13787,.0973));
	p+=dot(p,p.wzxy+33.33);
	return fract((p.xxyz+p.yzww)*p.zywx);
}

void start(){
	vec4 rnd=random4(float(NUMBER%100000u)+float(RANDOM_SEED%65521u));
	float side=(NUMBER%2u)==0u?1.:-1.;
	float u=rnd.z-.5;
	float v=rnd.w-.5;
	TRANSFORM=EMISSION_TRANSFORM;
	vec3 right=EMISSION_TRANSFORM[0].xyz;
	vec3 up=EMISSION_TRANSFORM[1].xyz;
	vec3 aft=EMISSION_TRANSFORM[2].xyz;
	CUSTOM=vec4(0.,rnd.x,thrust,0.);
	if(spark){
		TRANSFORM[3].xyz+=right*u*.17+aft*v*.16+up*.09*side;
		float strength=.51+.49*thrust;
		VELOCITY=right*(away.x*4.+u*9.5)*strength+up*(1.21+6.6*rnd.y)*strength;
		VELOCITY+=aft*((9.41*v+away.y*4.1)*strength-.31*road_speed);
		CUSTOM.w=.132+side*.126;
	}else{
		// Distribute the birth positions across the previous motion step.
		// With the 60 Hz simulation the car can cover 1.53 m per step.
		float past=fract(float(NUMBER%127u)*.8196601);
		TRANSFORM[3].xyz+=right*(side*axle.x+u*tread)+up*(.125+.15*rnd.x)+aft*(axle.y+.187*v+past*road_speed/60.);
		VELOCITY=right*(1.25*side+u*3.47)+aft*(v*.87-.207*road_speed)+up*(.276+2.25*rnd.x);
		CUSTOM.w=side;
	}
}

void process(){
	CUSTOM.x+=DELTA/LIFETIME;
	float age=CUSTOM.x;
	vec3 up=TRANSFORM[1].xyz;
	if(spark){
		// Drag, gravity and one damped ricochet. Store the projected height
		// alongside the simulation so a loop needs no global ground plane.
		VELOCITY*=exp(-DELTA*2.9);
		VELOCITY-=up*DELTA*24.;
		float vy=dot(up,VELOCITY);
		CUSTOM.w+=vy*DELTA;
		if(CUSTOM.w<0. && vy<0.){
			VELOCITY-=1.38*vy*up;
			CUSTOM.w=0.;
		}
		float f=1.-smoothstep(.15,.83+.17*CUSTOM.y,age);
		COLOR=vec4(mix(vec3(5.3,.28,.009),vec3(7.13,4.36,1.56),f*f*CUSTOM.y),f*CUSTOM.z);
		// The draw shader uses this direction to align the hot streak.
		TRANSFORM[2].xyz=normalize(VELOCITY+vec3(.0001));
		TRANSFORM[0].xyz=normalize(cross(up,TRANSFORM[2].xyz)+vec3(.00001));
	}else{
		VELOCITY*=exp(-DELTA*2.64);
		VELOCITY+=up*(DELTA*1.49);
		COLOR=vec4(vec3(.83,.889,.951),(.151+.103*CUSTOM.y)*CUSTOM.z*(1.-smoothstep(.0,.832,age)));
	}
	TRANSFORM[3].xyz+=VELOCITY*DELTA;
	if(age>=1.)ACTIVE=false;
}
