extends SceneTree
## Measure the real steering rack, tyre slip, yaw and stopping distances.
## The two corners on Jade Caldera and Abyss Run use actual road data.
const Driver = preload("res://race/driver.gd")
const Course = preload("res://race/course.gd")
const Vehicle = preload("res://race/vehicle.gd")
const Profile = preload("res://core/profile.gd")
const DT := 1./120.
enum { CRUISE, SLIDE, BRAKE }
var bad := 0
var checks := 0
var runs := 0
var trace := OS.get_cmdline_user_args().has("--trace")


func expect(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	if bad<10: push_error(label)
	bad += 1


func sample(c: Course,model: int,speed: float,mode: int) -> Vector4:
	var d:=Driver.new(c,0,model,true,true)
	d.distance=100.
	d.speed=speed
	d.input.gas=1.
	d.input.steer=1.
	d.input.drift=mode==SLIDE
	d.input.brake=float(mode==BRAKE)
	var early:=0.
	var late:=0.
	for i in 66:
		d.step(DT,i*DT)
		if i==0: expect(d.steer>0. and d.steering_rate>0.,"starts immediately")
		if i==29: early=rad_to_deg(d.heading)
		if i==59: late=rad_to_deg(d.heading)
	var radius:=d.speed*Driver.Dynamics.ROAD_RATE/d.steering_rate
	expect(radius>1. and early>0. and late>early,"progressive turn")
	return Vector4(early,late,radius,d.speed)


func stopping(c: Course,model: int) -> float:
	var d:=Driver.new(c,0,model,true,true)
	d.distance=100.
	d.speed=74.
	d.input.brake=1.
	for j in 400:
		d.step(DT,j*DT)
		if d.speed<.01: break
	expect(d.speed<.01 and d.distance>130. and d.distance<190.,"finite braking distance")
	return d.distance-100.


func fleet(c: Course) -> void:
	var min_angle:=90.
	var max_angle:=0.
	var samples: Array[Vector4]=[]
	var stops: Array[float]=[]
	var light:=Vector3.ZERO
	var heavy:=Vector3.ZERO
	var counts:=Vector2i.ZERO
	for id in Vehicle.RATINGS.size():
		var d:=Driver.new(c,0,id,true,true)
		var ratings: Dictionary = Vehicle.RATINGS[id]
		var weight_class: int = Vehicle.WEIGHT[id]
		var label: String=Vehicle.NAMES[id]+" "
		expect(weight_class>=1 and weight_class<=7 and d.mass==Driver.Dynamics.MASS[weight_class-1],label+"class")
		expect(d.vmax==Driver.Dynamics.top_speed(ratings.speed) and d.thrust==Driver.Dynamics.TORQUE[ratings.acceleration-1],label+"speed and acceleration")
		expect(d.brake_force==Driver.Dynamics.brake_force(ratings.braking,d.mass),label+"braking and weight")
		expect(d.grip_factor==Driver.Dynamics.grip(ratings.handling),label+"handling")
		expect(d.boost_factor==Driver.Dynamics.jet_factor(ratings.boost) and d.charge_rate==Driver.Dynamics.charging(ratings.boost) and d.tank_capacity==Driver.Dynamics.capacity(ratings.boost),label+"nitrox")
		var normal:=sample(c,id,74.,CRUISE)
		var slide:=sample(c,id,74.,SLIDE)
		var braking:=sample(c,id,74.,BRAKE)
		var boost:=sample(c,id,102.,CRUISE)
		var exit:=sample(c,id,50.,CRUISE)
		var stop:=stopping(c,id)
		samples.append(normal)
		stops.append(stop)
		expect(normal.z>38. and normal.z<85. and normal.x<13.,label+"full lock")
		expect(turns_more_tightly(slide,normal) and turns_more_tightly(braking,normal),label+"drift and braking tighten line")
		expect(radius_grows_with_speed(normal,boost,exit),label+"increasing radius at speed")
		var values := Vector3(normal.x,normal.z,stop)
		if weight_class<=2:
			light+=values
			counts.x+=1
		if weight_class>=6:
			heavy+=values
			counts.y+=1
		if trace or id in [1,3]:
			print("%02d %s class %d first 250 ms %.2f deg straight stop %.1f m, radii normal %.2f drift %.2f braking %.2f NX %.2f"%[id,Vehicle.NAMES[id],weight_class,normal.x,stop,normal.z,slide.z,braking.z,boost.z])
		min_angle=minf(min_angle,normal.x)
		max_angle=maxf(max_angle,normal.x)
	light/=counts.x
	heavy/=counts.y
	expect(light.x>heavy.x*1.22 and light.y*1.14<heavy.y and light.z<heavy.z,"fleet separation")
	expect(samples[1].x>samples[3].x*1.52 and samples[3].z>samples[1].z*1.25,"Snapfire / Ton Breaker")
	expect(stops[1]<stops[3]-3.,"stopping distance")
	expect(samples[1]==samples[35] and samples[25]==samples[36],"team variants")
	print("Class averages at 266 km/h [250 ms heading deg, turn radius m, braking m] light ",light," heavy ",heavy)
	print("Fleet turn-in %.2f to %.2f deg"%[min_angle,max_angle])


func turns_more_tightly(tighter: Vector4,normal: Vector4) -> bool:
	return tighter.z<normal.z*.78 and tighter.w<normal.w and tighter.y>normal.y


func radius_grows_with_speed(normal: Vector4,fast: Vector4,slow: Vector4) -> bool:
	return fast.z>normal.z*1.36 and normal.z>slow.z*1.4 and slow.x>normal.x and normal.x>fast.x


func corner(c: Course,link: int,start: float,model: int,mode: int) -> Vector3:
	var road:=c.roads[link]
	var d:=Driver.new(c,0,model,true,true)
	d.road_id=link
	d.distance=road.at(start-33.)
	d.speed=81.
	d.input.gas=1.
	var deviation:=0.
	var slowest:=150.
	var travel:=0.
	for tick in 780:
		var s:=road.local_m(d.distance)
		if s>=start+74. or d.road_id!=link: break
		if tick%6==0:
			d.input.steer=d.aim_at(road,s,0.,.05)
			d.input.drift=mode==SLIDE and absf(Driver.Dynamics.transport(road.sample(s).basis,road.sample(s+19.).basis))>.19
			if mode==BRAKE:
				var bound:=d.corner_speed(road,s,0.,.81,.1)
				d.input.brake=clampf((d.speed-bound)*.36,0.,1.)
				d.input.gas=1.-d.input.brake
		d.step(DT,tick*DT)
		deviation=maxf(deviation,absf(d.lane))
		slowest=minf(slowest,d.speed)
		travel+=d.travel
	runs+=1
	expect(d.road_id==link and travel>74. and d.steering_help==0,"stay on test road")
	return Vector3(deviation,d.rail_contacts,slowest)


func bends(c: Course,link: int,start: float) -> void:
	var stats: Array[Vector3]=[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
	for model in Vehicle.RATINGS.size():
		var series: Array[Vector3]=[]
		for mode in 3:
			var v:=corner(c,link,start,model,mode)
			stats[mode]+=v
			series.append(v)
		if trace: print(c.id,":",link," car",model," ",series)
	for i in 3: stats[i]/=Vehicle.RATINGS.size()
	print(Course.NAMES[c.id]," mean [max offset m, barriers, min m/s] gas / drift / brake ",stats)
	expect(stats[CRUISE].y>.5 and stats[SLIDE].y<stats[CRUISE].y and stats[BRAKE].y<stats[CRUISE].y,"turning line")
	expect(stats[SLIDE].x<stats[CRUISE].x*.9 and stats[BRAKE].x<stats[CRUISE].x*.9,"apex gain")


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.laps=3
	Profile.steering[0]=0
	fleet(preload("res://tests/lab.gd").straight())
	bends(Course.new(6),15,753.)
	bends(Course.new(7),25,61.)
	print("Weight 37 cars, ",runs," real corners, ",checks," checks, ",bad," failures")
	quit(int(bad>0))
