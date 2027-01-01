// Smooth, rigid translation shared by a flying chassis and its sockets.
// xy is the unmodified horizontal origin in the world.
float chassis_seed(vec2 origin){
	return fract(sin(dot(origin,vec2(.73,.58)))*193.);
}
vec3 chassis_motion(float seed_value,float clock){
	float t=clock*.51+seed_value*6.28;
	return vec3(.284*sin(1.7*t),.729*sin(t),0.);
}
