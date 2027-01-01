extends SceneTree
## Throttle, brake and steering tests use the in-game driver on a straight
## test section. Measure speed in mph for comparison with the source HUD.
const Driver = preload("res://race/driver.gd")
const Course = preload("res://race/course.gd")
const Vehicle = preload("res://race/vehicle.gd")
const Profile = preload("res://core/profile.gd")
const Gearbox = preload("res://core/gearbox.gd")
const Pilot = preload("res://tests/pilot.gd")
const Race = preload("res://race/race.gd")
const MPH := 2.23693629
const CARS := [35,2,3,15,17,34,21,8,23,11,32,24,9,12,20]
const CLOCK := [.4,1.2,2.,3.,4.]
# Representative measured starts in each torque class, rounded to the
# closest displayed mph. The current scale uses six acceleration classes.
const EXPECTED := [[34,59,76,93,106],[35,62,80,97,112],[37,62,83,100,115],
	[37,65,87,105,122],[39,66,90,109,126],[40,70,91,113,131]]
var bad := 0
var checks := 0
var largest_error := 0.


func expect(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	if bad<10: push_error(label)
	bad += 1


func launch(c: Course,m: int,hz: int) -> void:
	var dt := 1./hz
	var d := Driver.new(c,0,m,true,true)
	d.steering_help = 0
	var nameplate := "%s %d "%[Vehicle.NAMES[m],hz]
	var gearbox := Gearbox.new(m)
	d.distance = 100.
	d.input.steer = 1.
	for i in hz: d.step(dt,dt*i)
	expect(d.speed==0. and d.heading==0. and d.lane==0. and d.body_roll==0.,nameplate+"steering while parked")
	d.input.steer = 0.
	for i in hz/3: d.step(dt,dt*i)
	d.input.gas = 1.
	var rating: int = Vehicle.RATINGS[m].acceleration
	var next := 0
	var scrub := 0.
	var squat := 0.
	for frame in range(1,4*hz+1):
		d.step(dt,dt*frame)
		gearbox.step(d,dt)
		scrub = maxf(scrub,gearbox.skid)
		squat = maxf(squat,d.body_pitch)
		if frame==roundi(CLOCK[next]*hz):
			var error := absf(d.speed*MPH-EXPECTED[rating-1][next])
			largest_error = maxf(largest_error,error)
			expect(error<3.65,nameplate+"pull at %.1f s: %.1f mph"%[CLOCK[next],d.speed*MPH])
			next+=1
	expect(next==CLOCK.size(),nameplate+"samples")
	expect(scrub>.15 and d.wheelspin<.1 and gearbox.skid==0.,nameplate+"wheelspin")
	expect(squat>.02 and squat<.052,nameplate+"launch pitch")
	var start := d.speed
	d.input.gas = 0.
	for i in hz: d.step(dt,4.+i*dt)
	expect(start-d.speed>2.65 and start-d.speed<4.2,nameplate+"overrun")
	d.input.gas = 1.
	d.input.brake = 1.
	var dive := 0.
	for i in hz*2:
		d.step(dt,5.+i*dt)
		dive = minf(dive,d.body_pitch)
	expect(d.speed==0. and dive<-.02 and dive>-.06,nameplate+"pedal priority")
	d.input.brake = 0.
	d.input.drift = true
	for i in hz: d.step(dt,7.+i*dt)
	expect(d.speed>20. and not d.drift and not d.reverse_speed,nameplate+"drift button alone does not brake while accelerating")
	d.speed = 58.
	d.input.steer = .65
	for i in hz/2: d.step(dt,8.+i*dt)
	var yaw := d.body_frame().basis.z
	expect(d.slide>.43 and d.slide<.84 and d.heading>.21 and d.body_roll>.012 and d.lateral_speed>6.,nameplate+"proportional slide at 65% steering")
	d.input.steer = 0.
	d.input.drift = false
	d.step(dt,8.5)
	expect(d.body_frame().basis.z.angle_to(yaw)<.055,nameplate+"release continuity")
	for i in hz/2: d.step(dt,8.5+i*dt)
	var exit_angle := d.heading
	for i in hz/2: d.step(dt,9.+i*dt)
	expect(absf(d.heading-exit_angle)<.002 and d.heading>.27 and absf(d.steering_rate)<.003,nameplate+"no automatic alignment")
	expect(absf(d.tire_slip)<.024 and absf(d.drift_angle)<.001 and d.slide==0. and absf(d.body_roll)<.001,nameplate+"grip recovery")
	# Return to the test line for independent longitudinal measurements.
	d.lane = 0.
	d.heading = 0.
	d.lateral_speed = 0.
	d.speed = 88.6
	for i in hz: d.step(dt,9.5+i*dt)
	expect(d.speed>d.vmax-.01 and d.speed<minf(86.,d.vmax+3.1),nameplate+"boost overrun")
	d.input.brake = 1.
	d.speed = 104.
	for i in hz/2: d.step(dt,10.5+i*dt)
	# Half a second of full braking from 104 m/s, including the drag
	# which decreases as speed drops. The lower bound uses the initial
	# resistance across the whole half-second.
	var force := d.brake_force+1.84
	var minimum := 104.-.5*(force+.00058*104.*104.)
	var maximum := 104.-.5*(force+.00058*minimum*minimum)
	expect(d.speed<maximum and d.speed>minimum,nameplate+"braking from boost")
	var rising := Driver.Dynamics.acceleration(45.,d.thrust,1.,0.,-.18,0.)
	var falling := Driver.Dynamics.acceleration(45.,d.thrust,1.,0.,.18,0.)
	expect(falling>rising+2.9 and falling<rising+3.,nameplate+"grade")


func telemetry(n: int) -> void:
	Profile.track = n
	Profile.mode = Profile.QUICK
	Profile.cars[0] = CARS[n]
	var race := preload("res://race/race.tscn").instantiate() as Race
	root.add_child(race)
	race.set_physics_process(false)
	race.input_enabled = false
	var d := race.drivers[0]
	var gap := 0.
	for j in 6:
		var grid := race.drivers[5-j]
		var offset := -grid.distance/race.course.roads[race.course.last].rate
		expect(absf(offset-(8.+12.25*j))<.01 and absf(absf(grid.lane)-4.08)<.01,"stagger "+str(j))
		if j>0: expect(grid.lane*gap<0.,"alternate sides")
		gap = grid.lane
	var times := [48,96,144,192,240,360,480,600,720,840,984,1068,1128,1224,1320,1397,1440,1500,1560,1620,1680,1700,1800]
	var stamp := 0
	var phases := []
	var mph := PackedInt32Array()
	var old := -1.
	for i in 2700:
		if i%8==0: Pilot.command(d,race.props,n)
		race._physics_process(1./120.)
		if d.flight>=0. and old<0.:
			phases.append("takeoff %.3f/%.1f"%[race.elapsed,d.speed*MPH])
			if n==0: expect(absf(race.elapsed-11.97)<.44 and absf(d.speed*MPH-199.)<1.,"Cube takeoff")
		if d.flight<0. and old>=0.:
			phases.append("touchdown %.3f/%.1f"%[race.elapsed,d.speed*MPH])
			if n==0: expect(absf(race.elapsed-14.15)<.44 and absf(d.speed*MPH-165.)<3.,"Cube landing")
		old=d.flight
		if roundi(race.elapsed*120.)==times[stamp]:
			mph.append(roundi(d.speed*MPH))
			stamp+=1
			if stamp==times.size(): break
	print(n," ",Vehicle.NAMES[d.model],"  ",mph,"  contacts ",d.rail_contacts," / ",d.car_contacts," ",phases)
	if n==0: expect(phases.size()==2,"first jump")
	expect(mph.size()==times.size() and mph[4]>60 and mph[6]>90,"launch on "+Course.NAMES[n])
	race.queue_free()
	await process_frame


func run() -> void:
	var c := preload("res://tests/lab.gd").straight()
	for m in Vehicle.NAMES.size():
		for hz: int in [60,120,240]: launch(c,m,hz)
	print("Level straight, 37 cars, 60 / 120 / 240 Hz, largest deviation %.2f mph"%largest_error)
	if OS.get_cmdline_user_args().has("--grid"):
		for n in CARS.size(): await telemetry(n)
	print("Launch ",checks," checks, ",bad," failures")
	quit(int(bad>0))


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	run.call_deferred()
