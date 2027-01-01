extends SceneTree
## Contact point, spark direction, momentum and wheel effects regression.
const Profile = preload("res://core/profile.gd")
const Race = preload("res://race/race.gd")
const Driver = preload("res://race/driver.gd")
const Impact = preload("res://race/impact.gd")
const Vehicle = preload("res://race/vehicle.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.track = 0
	Profile.players = 2
	Profile.mode = Profile.MULTI
	Profile.settings.quality = 2
	run.call_deferred()


func expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		if failures<=24: push_error(label)


func bounds() -> void:
	var cases := 0
	var headings := 0
	for i in Vehicle.NAMES.size():
		var a := Vehicle.dimensions(i)
		for j in Vehicle.NAMES.size():
			var b := Vehicle.dimensions(j)
			var note := " %s vs %s"%[Vehicle.NAMES[i],Vehicle.NAMES[j]]
			for end in [Vector2(a.x+b.x,0),Vector2(-a.x-b.x,0),
					Vector2(0,a.y+b.z),Vector2(0,-a.z-b.y)]:
				var axis: Vector2 = end.normalized()
				var apart := Driver.Hull.separate(a,0.,b,0.,end+axis*.02)
				var overlap := Driver.Hull.separate(a,0.,b,0.,end-axis*.08)
				expect(apart==Vector2.ZERO,"Clearance"+note)
				expect(overlap.distance_to(axis*.08)<.00001,"Contact depth"+note)
				cases+=1
			var sa := sin(float(i*213+j))*.52
			var sb := cos(float(i+j*317))*.57
			for k in 6:
				var p := Vector2(sin(k*2.7+j*.1)*(a.x+b.x)*1.31,cos(k*3.1+i*.7)*(a.z+b.y)*.99)
				var hit := Driver.Hull.separate(a,sa,b,sb,p)
				var reverse := Driver.Hull.separate(b,sb,a,sa,-p)
				expect(hit.is_equal_approx(-reverse) or (hit+reverse).length()<.00002,"Reverse drift"+note)
				if not hit.is_zero_approx():
					var cleared := Driver.Hull.separate(a,sa,b,sb,p+hit*1.001)
					expect(cleared.length()<.0001,"Smallest escape"+note)
					headings+=1
	print(cases," axis checks, ",headings," drift overlaps")


func pair(race: Race, offset: Vector2, gap: float) -> void:
	var a := race.drivers[0]
	var b := race.drivers[1]
	for d in [a,b]:
		d.flight = -1.
		d.collision = 0.
		d.side_kick = 0.
		d.road_id = race.course.first
		d.lane = 0.
		d.distance = 6.
		d.lateral_speed = 0.
		d.impact_slip = 0.
		d.impact_yaw = 0.
		d.impact_spin = 0.
		d.impact_turn = 0.
		d.turn_kick = 0.
		d.steering_rate = 0.
		d.heading = 0.
		d.speed = 48.
		d.travel = .46
	a.distance += offset.y*race.course.roads[0].rate
	a.previous_distance = a.distance-.4
	b.previous_distance = b.distance-.4
	a.lane = offset.x
	a.lateral_speed = -signf(offset.x)*gap
	b.speed += signf(offset.y)*gap
	# For a side hit, supply equal *longitudinal* speeds. The dashboard
	# now shows the magnitude of the two-dimensional velocity.
	var speed := a.speed*Impact.RATE
	a.speed = Vector2(speed,a.lateral_speed).length()/Impact.RATE
	var before := a.lateral_speed*a.mass+b.lateral_speed*b.mass
	var start := Impact.velocity(a)*a.mass+Impact.velocity(b)*b.mass
	var energy := kinetic(a)+kinetic(b)
	Impact.ground(a,b,offset,0.)
	var impact := signf(offset.x)!=0.
	var contact := a.contact_point
	var label := " %s at %.1f m/s"%[offset,gap]
	expect(a.contact_slot==b.slot and b.contact_slot==a.slot,"Mutual impact"+label)
	expect(contact.is_equal_approx(-b.contact_point),"Opposing contacts"+label)
	expect(a.collision>0. and b.collision>0.,"Reaction"+label)
	var after := Impact.velocity(a)*a.mass+Impact.velocity(b)*b.mass
	expect(after.distance_to(start)<.0001,"Linear momentum"+label)
	expect(kinetic(a)+kinetic(b)<energy,"No new energy"+label)
	expect(a.side_kick==0. and b.side_kick==0.,"No extra velocity"+label)
	if impact:
		expect(signf(contact.x)==-signf(offset.x),"Correct contact side"+label)
		expect(absf(Impact.velocity(a).y-Impact.velocity(b).y)<.0001,"No false forward impulse"+label)
		expect(absf(before-(a.lateral_speed*a.mass+b.lateral_speed*b.mass))<.001,"Lateral momentum"+label)
	else:
		expect(signf(contact.y)==signf(offset.y),"Correct bumper"+label)
		expect(absf(a.lateral_speed)+absf(b.lateral_speed)<.001 and a.side_kick==0.,"No false sideways kick"+label)
		expect(absf(a.turn_kick)+absf(b.turn_kick)<.00001,"Central impact applies no yaw"+label)
	for d: Driver in [a,b]:
		d.draw_vehicle(1./120.)
		var p := d.rig.sparks.position
		var point := d.contact_point
		var hull := d.rig.footprint
		expect(is_equal_approx(p.x,point.x*hull.x),"Spark X"+label)
		expect(is_equal_approx(p.z,point.y*(hull.z if point.y<0 else hull.y)),"Spark Z"+label)
		expect(d.rig.sparks.emitting and d.rig.spark_life>0.,"Spark start"+label)
		for j in 17: d.draw_vehicle(1./120.)
		expect(not d.rig.sparks.emitting,"Burst termination"+label)


func kinetic(d: Driver) -> float:
	return .5*(d.mass*Impact.velocity(d).length_squared()+Impact.inertia(d)*d.turn_kick*d.turn_kick)


func glance(race: Race,side: float) -> void:
	var a := Driver.new(race.course,0,1,true,true)
	var b := Driver.new(race.course,1,2,false,true)
	a.lane = side*.84
	a.speed = 77.
	b.speed = 62.
	a.distance = 100.
	b.distance = a.distance+(a.hull.z+b.hull.y-.07)*a.road().rate
	a.previous_distance = a.distance-.5
	b.previous_distance = b.distance-.5
	var initial := kinetic(a)+kinetic(b)
	var momentum := Impact.velocity(a)*a.mass+Impact.velocity(b)*b.mass
	Impact.ground(a,b,Vector2(a.lane,-a.hull.z-b.hull.y+.07),0.)
	expect(side*a.turn_kick<-.16 and side*b.turn_kick<-.16,"Opposite side reverses the steering moment")
	expect(kinetic(a)+kinetic(b)<initial,"Glancing collision must dissipate energy")
	expect((Impact.velocity(a)*a.mass+Impact.velocity(b)*b.mass).distance_to(momentum)<.0001,"Glancing collision momentum")
	var count := a.car_contacts
	a.speed = 39.
	b.speed = 62.
	var angular := a.turn_kick
	Impact.ground(a,b,Vector2(a.lane,-a.hull.z-b.hull.y+.063),0.)
	expect(angular==a.turn_kick and a.car_contacts==count and absf(a.speed-39.)<.001,"No impulse while separating")


func flying(race: Race) -> void:
	var a := Driver.new(race.course,0,1,true,true)
	var b := Driver.new(race.course,1,1,false,true)
	var arc := race.course.roads[race.course.roads[0].exits[0]]
	for d in [a,b]:
		d.distance = arc.at(arc.length*.5)
		d.road_id = arc.id
		d.air.launch(arc.frames[0].basis,d.mass,88.,79.,0.,0.,true)
		d.air_time = 2.
		d.air_rate = arc.length*.5
		d.flight = .5
		d.speed = 82.
	a.lane = -.84
	b.lane = .84
	a.lateral_speed = 6.
	b.lateral_speed = -6.
	b.air.height = 3.9
	Impact.airborne(a,b)
	expect(a.lane==-.84 and b.lane==.84 and a.car_contacts==0,"Different elevations pass cleanly")
	b.air.height = 0.
	Impact.airborne(a,b)
	expect(a.car_contacts==1 and b.car_contacts==1,"Airborne counter-impulse")
	expect(a.lane<-.84 and b.lane>.84 and absf(a.lane+b.lane)<.0001,"Equal motion for player and CPU")
	expect(a.lateral_speed<0. and absf(a.lateral_speed+b.lateral_speed)<.0001,"Lateral flight momentum %.6f %.6f"%[a.lateral_speed,b.lateral_speed])
	expect(absf(a.air.yaw_rate)+absf(b.air.yaw_rate)<.0001,"A parallel scrape cannot spin either body")
	expect(absf(a.lane)<1.17,"No forced 3.17 m separation")


func rigs() -> void:
	for model in Vehicle.NAMES.size():
		var car := Vehicle.new()
		root.add_child(car)
		car.build(model,-1,true)
		var wheel := car.wheels.get_child(2) as Node3D
		var tyre := car.marks.tyre
		var label: String = Vehicle.NAMES[model]
		expect(is_equal_approx(tyre.x,absf(wheel.position.x)) and absf(tyre.z-wheel.position.z)<.007,"Contact patch "+label)
		expect(car.marks.nozzle.is_equal_approx(Vehicle.PIPES[model]),"Jet at exhaust "+label)
		var material := (car.smoke.draw_pass_1 as QuadMesh).material as ShaderMaterial
		expect(material.get_shader_parameter("fields")!=null,"Smoke modulation "+label)
		for side in [-1.,1.]:
			car.strike(Vector2(side,-.58),.8,65.,true)
			car.animate(1./60.,.91,.73,.01,.037,false,false,1.,false,.22,6.)
			expect(car.sparks.emitting and car.smoke.emitting and signf(car.sparks.position.x)==side,"Rail impact "+label)
			car.animate(1./60.,.61,.0,0.,0.,false,true,1.,false,.05,7.)
			expect(not car.smoke.emitting and not car.sparks.emitting,"No airborne scrub "+label)
			car.touchdown(Basis(Vector3.FORWARD,side*.96),Vector2(side,-1.),.89,52.)
			car.animate(1./60.,.91,0.,0.,0.,false,false,0.,false,0.)
			expect(car.sparks.emitting and car.smoke.emitting and signf(car.sparks.position.x)==side and car.sparks.position.z<0.,"Struck front corner "+label)
			car.animate(.31,.91,0.,0.,0.,false,false,0.,false,0.)
			car.animate(1./60.,.91,0.,0.,0.,false,false,0.,false,0.)
			expect(not car.sparks.emitting and not car.smoke.emitting,"Scrub settles "+label)
			car.touchdown(Basis(Vector3.FORWARD,side*.48),Vector2(side,1.),.19,64.)
			car.animate(1./60.,.91,0.,0.,0.,false,false,0.,false,0.)
			expect(not car.sparks.emitting and car.smoke.emitting,"Tyre-only touchdown "+label)
			car.animate(.3,.91,0.,0.,0.,false,false,0.,false,0.)
		car.free()


func run() -> void:
	bounds()
	rigs()
	var race := preload("res://race/race.tscn").instantiate() as Race
	root.add_child(race)
	current_scene = race
	race.set_physics_process(false)
	var a := race.drivers[0].hull
	var b := race.drivers[1].hull
	for offset in [Vector2(0.,-a.z-b.y+.15),Vector2(0.,a.y+b.z-.15),
			Vector2(-a.x-b.x+.15,0.),Vector2(a.x+b.x-.15,0.)]:
		var last := 0.
		for speed in [4.1,7.6,13.,18.5]:
			pair(race,offset,speed)
			var impact := race.drivers[0].impact_strength
			expect(impact>last,"Rising contact impulse")
			last = impact
	for sign_side in [-1.,1.]: glance(race,sign_side)
	flying(race)
	print("Contact ",checks," checks, ",failures," failures")
	Profile.close_game(self,int(failures>0))
