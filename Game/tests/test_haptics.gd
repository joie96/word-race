extends SceneTree
## Sample the same mixer that drives the two physical motors. No test
## sends vibration commands, including on machines with connected pads.
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Rumble = preload("res://race/rumble.gd")
const Vehicle = preload("res://race/vehicle.gd")
const Profile = preload("res://core/profile.gd")
var checks := 0
var bad := 0
var c: Course
var d: Driver
var mixer: Rumble
var dt := 1./120.


func expect(ok: bool,reason: String) -> void:
	checks += 1
	if ok: return
	if bad<10: push_error(reason)
	bad += 1


func build(model := 1,seat := 0) -> void:
	d = Driver.new(c,seat,model,true,true)
	d.input.pad = 16+seat
	d.input.using_pad = true
	mixer = Rumble.new(d)
	mixer.update(dt,true,false)


func tick(grid := false) -> Vector2:
	mixer.update(dt,grid,false)
	var v := mixer.output
	expect(not mixer.supported and mixer.sent.is_zero_approx(),"Test isolation")
	expect(v.is_finite() and v.x>=0. and v.y>=0. and v.x<=1. and v.y<=1.,"Motor range")
	return v


func launch(model: int,seat: int,hz: int) -> void:
	dt = 1./hz
	build(model,seat)
	var label := "%d seat %d %d Hz "%[model,seat,hz]
	expect(tick(true)==Vector2.ZERO,label+"waiting")
	d.input.gas = 1.
	var punch := tick(true)
	for i in hz*2: tick(true)
	var idle := tick(true)
	expect(idle.length()>.039 and punch.y>punch.x and punch.y>idle.y*2.,label+"rev and decay")
	var green := tick(false)
	expect(green.y>.25 and green.y>idle.y*2.,label+"green light")
	var shifts := 0
	var spin := 0.
	for i in hz:
		d.speed = i*62.*dt
		d.wheelspin = maxf(0.,22.-d.speed)
		tick()
		if mixer.transmission.changed:
			shifts+=1
			expect(mixer.impact.y>.11,label+"transmission")
		spin=maxf(spin,mixer.tyres.x)
	expect(shifts>=3 and spin>.15 and mixer.tyres.x<.01,label+"slip catches")
	d.input.gas = 0.
	d.speed = 78.
	for i in hz: tick()
	var roll := tick()
	d.input.brake = .31
	var easy := tick()
	d.input.brake = 1.
	var peak := 0.
	var light := 2.
	for i in hz/3:
		var brake := tick()
		peak = maxf(peak,brake.y)
		light = minf(light,brake.y)
	expect(easy.y>roll.y and light>easy.y and peak>light+.05,label+"brake modulation")
	d.input.brake = 0.
	d.slide = .8
	d.tire_slip = -.32
	tick()
	expect(mixer.tyres.x>.15 and mixer.tyres.y>.085,label+"drift")
	d.crest.active = true
	d.input.gas = 1.
	d.input.brake = 1.
	for i in hz/3: tick()
	expect(tick()==Vector2.ZERO and mixer.tyres==Vector2.ZERO and mixer.road==Vector2.ZERO,label+"off wheels")
	d.crest.active = false
	d.heave_velocity = -1.02
	tick()
	expect(mixer.impact.y>.05,label+"road contact")
	d.flight = .3
	for i in hz/2: tick()
	expect(tick()==Vector2.ZERO,label+"no engine or tyre chatter in free flight")
	d.boost_ratio = .3
	d.boosting = true
	var soft := tick()
	d.boost_ratio = 1.
	var full := tick()
	expect(soft.length()>.033 and full.y>soft.y*2.9,label+"metered airborne boost")
	d.boosting = false
	d.flight = -1.
	d.landed = .34
	d.air.contact_age = 0.
	d.landing_force = .48
	d.air.quality = .985
	d.cue.emit("land")
	tick()
	var clean := mixer.impact
	for i in hz/2: tick()
	d.air.quality = .12
	d.landing_force = 1.53
	d.cue.emit("bump")
	tick()
	expect(clean.y>.25 and mixer.impact.y>clean.y+.25 and mixer.impact.x>clean.x+.2,label+"angled landing")
	if model==1 and seat==0 and hz==120:
		print("Heavy motor rev %.3f idle %.3f green %.3f coast %.3f brake %.3f to %.3f, boost %.3f"%[punch.y,idle.y,green.y,roll.y,light,peak,full.y])
	mixer.stop()


func collision(seat: int,hit_speed: float,other: int) -> Vector2:
	build(4,seat)
	tick()
	d.hit(.03,1.,other,Vector2(.6,.81),hit_speed)
	var pulse := tick()
	for i in 44: tick()
	expect(tick()==Vector2.ZERO and mixer.taps.is_empty(),"Impact decays")
	return pulse


func car_collision() -> void:
	# Isolate collision pulses from automatic gear changes at 58 m/s.
	var engine: int = Profile.feedback.engine
	Profile.feedback.engine = 0
	var road := preload("res://tests/lab.gd").straight()
	var impact := preload("res://race/impact.gd").new()
	var a := Driver.new(road,0,1,true,true)
	var b := Driver.new(road,1,3,true,true)
	var light := Rumble.new(a)
	var truck := Rumble.new(b)
	a.input.pad = 11
	b.input.pad = 12
	for driver in [a,b]:
		driver.input.using_pad = true
		driver.distance = 110.
		driver.speed = 58.
	a.lane = -a.hull.x-b.hull.x+.05
	b.lane = 0.
	a.lateral_speed = 10.
	light.update(dt,false,false)
	truck.update(dt,false,false)
	impact.collide([a,b])
	for feedback in [light,truck]:
		feedback.update(dt,false,false)
		var pulse: Vector2 = feedback.impact
		expect(pulse.x>.1 and pulse.y>pulse.x,"actual car impact drives both motors")
		for tick_index in 10: feedback.update(dt,false,false)
		expect(feedback.impact.x<.08 and feedback.impact.y>.15,"low motor carries the second part of the hit")
		for tick_index in 38: feedback.update(dt,false,false)
		expect(feedback.impact.is_zero_approx(),"no sustained vibration after contact")
	Profile.feedback.engine = engine
	expect(a.impact_strength>b.impact_strength and absf(a.lateral_speed-10.)>b.lateral_speed,"heavier car less displaced and less shaken")


func events() -> void:
	dt = 1./120.
	car_collision()
	for i in 4:
		var low := collision(i,3.,5)
		var high := collision(i,24.,5)
		var post := collision(i,24.,-1)
		expect(low.y>.1 and high.y>low.y*2.7,"Contact velocity P%d"%i)
		expect(post.y<high.y and post.x>high.x,"Wall and door P%d"%i)
		Profile.feedback["p%d"%(i+1)] = 4
		var scaled := collision(i,24.,5)
		expect(scaled.is_equal_approx(high*.5),"Half strength P%d"%i)
		Profile.feedback["p%d"%(i+1)] = 0
		expect(collision(i,24.,5)==Vector2.ZERO,"Off P%d"%i)
		expect(collision((i+1)%4,24.,5).is_equal_approx(high),"Independent P%d"%i)
		Profile.feedback["p%d"%(i+1)] = 8
	for sound in ["wheel","thud","pylon","field","surge","launch","boost"]:
		build()
		tick()
		d.cue.emit(sound)
		expect(tick().length()>.07,sound+" pulse")
		for i in 36: tick()
		expect(tick()==Vector2.ZERO,sound+" decay")
	for reason in ["pad","swap","keyboard","reset","fall","finish","pause","muted"]:
		build()
		d.cue.emit("thud")
		d.cue.emit("field")
		expect(tick().length()>.36,reason+" mix")
		match reason:
			"pad": d.input.pad = -1
			"swap": d.input.pad += 1
			"keyboard": d.input.using_pad = false
			"reset": d.reset_cooldown = 2.
			"fall": d.missed_time = .73
			"finish": d.finish = 26.
			"muted": Profile.feedback.p1 = 0
			"pause": mixer.stop()
		if reason!="pause": tick()
		expect(mixer.output.is_zero_approx() and mixer.taps.is_empty(),reason+" silences both motors")
		Profile.feedback.p1 = 8
	for group in Rumble.LEVELS.slice(4):
		var preset: int = Profile.feedback[group]
		Profile.feedback[group] = 0
		build()
		match group:
			"engine": d.input.gas = 1.
			"tyres":
				d.speed = 21.
				d.input.brake = 1.
				mixer.transmission.gear = 1
			"road": d.heave_velocity = 1.6
			"impact": d.hit(.2,-1.,2,Vector2.ZERO,21.)
			"jet":
				d.boosting = true
				d.boost_ratio = 1.
				d.cue.emit("boost")
		expect(tick(group=="engine").is_zero_approx(),group+" mute")
		Profile.feedback[group] = preset
	for key in Rumble.LEVELS: Profile.feedback[key] = 10
	build()
	for pulse in 45: d.cue.emit("thud")
	expect(tick().y>.99,"Saturation bounded")
	mixer.stop()
	expect(mixer.output==Vector2.ZERO and mixer.device==-1 and not mixer.running,"Exit silence")


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.mode = Profile.QUICK
	Profile.settings.sound = 0
	run.call_deferred()


func run() -> void:
	c = Course.new(0)
	for hz in [60,120,240]:
		for model in Vehicle.NAMES.size():
			launch(model,(model+3)%4,hz)
		await process_frame
	events()
	print("Vibration ",checks," checks, ",bad," failures")
	quit(int(bad>0))
