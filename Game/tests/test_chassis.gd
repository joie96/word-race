extends SceneTree
## A controllable drift must have a continuum of rear angles, even after
## holding the same steering input for long enough to reach steady state.
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Impact = preload("res://race/impact.gd")
const Fleet = preload("res://race/fleet.gd")
const Lab = preload("res://tests/lab.gd")
var failures := 0
var checks := 0
var largest := 0.
var sweep := 0


func expect(condition: bool,reason: String) -> void:
	checks+=1
	if condition: return
	if failures<12: push_error(reason)
	failures+=1


func sample(c: Course, model: int, pressure: float, hz: int, trail := false) -> Vector4:
	var dt := 1./hz
	var d := Driver.new(c,0,model,true,true)
	d.speed = 63.
	d.distance = 100.
	d.input.gas = 1.
	d.input.steer = pressure
	d.input.drift = not trail
	var label := "%s %d Hz stick %.2f "%[Fleet.NAMES[model],hz,pressure]
	for i in roundi(hz*.58):
		if trail: d.input.drift = i==roundi(.162*hz)
		var old := d.drift_angle
		d.step(dt,i*dt)
		largest = maxf(largest,absf(d.drift_angle-old)/dt)
		expect(absf(d.drift_angle-old)<dt*4.3,label+"no sudden swing")
	var effect := Vector4(d.slide,rad_to_deg(absf(d.drift_angle)),d.nitro-28.,d.wheelspin)
	if pressure<.11:
		expect(not d.drift and effect.is_zero_approx(),label+"no accidental drift or free NX")
	elif pressure<=.25:
		expect(effect.x<.18 and effect.y<3.,label+"small steering angle")
	elif pressure<.4:
		expect(effect.x>.12 and effect.x<.4 and effect.y<9.,label+"gentle drift")
	elif pressure<.8:
		expect(effect.x>.29 and effect.x<.91 and effect.y<24.,label+"intermediate steering angle")
	elif pressure==1.:
		expect(d.drift and effect.x>.97 and effect.y>17. and effect.y<33.,label+"full drift")
		expect(d.front_steer<0.,"countersteer relative to body "+label)
		d.input.steer = -.64
		for i in roundi(.14*hz): d.step(dt,1.+i*dt)
		expect(absf(d.drift_angle)<.21 and d.front_steer<-.16,label+"catch the slide before changing direction")
	d.input.steer = 0.
	d.input.drift = false
	for i in hz: d.step(dt,2.+i*dt)
	expect(absf(d.drift_angle)<.002 and d.slide==0. and not d.drift and absf(d.front_steer)<.01,label+"settle")
	sweep+=1
	return effect


func turn_sweep(c: Course,model: int) -> void:
	var readings: Array[Vector4] = []
	for pressure: float in [0.,.07,.2,.35,.5,.65,.75,1.]:
		var reference := sample(c,model,pressure,120)
		for hz in [60,240]:
			var reading := sample(c,model,pressure,hz)
			expect(absf(reading.y-reference.y)<.8 and absf(reading.z-reference.z)<.43,"consistent drift across rates")
		if pressure>.1:
			var prior := readings[-1]
			expect(reference.x>prior.x and reference.y>prior.y and reference.z>prior.z and reference.w>prior.w,"steer increases angle, charge and tyre scrub")
		readings.append(reference)
	var moderate := sample(c,model,.5,120,true)
	var large := sample(c,model,1.,120,true)
	expect(moderate.y<large.y*.57 and moderate.z<large.z*.79,"handbrake tap follows steering")
	if model in [0,3,12,16,19,25]:
		print(Fleet.NAMES[model]," rear at 20, 50, 75 and 100%%: %.2f, %.2f, %.2f, %.2f deg"%[readings[2].y,readings[4].y,readings[6].y,readings[7].y])


func struck(c: Course,model: int) -> Vector3:
	# Same car, contact normal and relative velocity hitting different targets.
	var a := Driver.new(c,0,model,true,true)
	var b := Driver.new(c,1,0,true,true)
	a.distance = 150.
	b.distance = 150.
	a.lane = a.hull.x+b.hull.x-.18
	b.lateral_speed = 11.
	b.speed = Vector2(48.,11.).length()/Impact.RATE
	a.speed = 48./Impact.RATE
	var x := a.lane
	Impact.ground(a,b,Vector2(a.lane,0.),0.)
	expect(a.car_contacts==1 and b.car_contacts==1 and a.lateral_speed>0.,"side contact registered")
	return Vector3(a.lane-x,a.lateral_speed,a.mass)


func push_side(a: Driver,attacker: int,side: float,closing: float) -> void:
	var b := Driver.new(a.course,1,attacker,true,true)
	b.distance = a.distance
	b.lane = a.lane-side*(a.hull.x+b.hull.x-.1)
	var v := Impact.velocity(a)
	b.lateral_speed = v.x+side*closing
	b.speed = Vector2(v.y,b.lateral_speed).length()/Impact.RATE
	Impact.ground(a,b,Vector2(a.lane-b.lane,0.),0.)


# The smaller initial impulse of a heavy car must also leave it closer
# to its original line after one second of unassisted driving. Test
# different opponents and both mirrors, including the slow tyre response
# of a heavy truck with a low handling rating.
func settled_contact(c: Course) -> void:
	var trials := 0
	for opponent: int in [19,0,3]:
		for speed: float in [4.,11.,18.]:
			var offsets := {}
			for model in Fleet.NAMES.size():
				var weight: int = Fleet.WEIGHT[model]
				for side: float in [-1.,1.]:
					var a := Driver.new(c,0,model,true,true)
					a.distance = 150.
					a.speed = 48./Impact.RATE
					a.input.gas = 1.
					push_side(a,opponent,side,speed)
					var first := side*a.lane
					expect(first>0. and side*a.impact_slip>0.,"lateral impulse")
					for i in 120: a.step(1./120.,(i+1)/120.)
					expect(a.lane*side>first and absf(a.lateral_speed)<.001 and a.impact_slip==0.,"contact settles")
					expect(absf(a.heading)<.00001 and a.steer==0. and not a.steering_help,"no artificial turn")
					if offsets.has(weight):
						expect(absf(offsets[weight]-a.lane*side)<.001,"same mass, same central response")
					offsets[weight] = a.lane*side
					trials+=1
			for weight in range(2,8):
				expect(offsets[weight]<offsets[weight-1]*.98,"less displacement with higher mass after tyre recovery")
			if opponent==0 and speed==11.:
				print("Reefline GT strike, offset after 1 s by weight (m): ",offsets)
	print("Settled contacts ",trials)
	# A second physical hit can arrive before another sound is played.
	for side: float in [-1.,1.]:
		var a := Driver.new(c,0,1,true,true)
		a.distance = 150.
		a.speed = 48./Impact.RATE
		push_side(a,0,side,11.)
		for i in 5: a.step(1./120.,(i+1)/120.)
		expect(a.impact_slip*side>0. and a.collision>0.,"first impulse still present")
		push_side(a,3,-side,16.)
		expect(a.impact_slip*side<0. and a.lateral_speed*side<0. and a.car_contacts==1,"opposite impulse during cue cooldown")
		a.input.steer = side
		a.step(1./120.,.05)
		expect(a.steer*side>0. and a.steering_rate*side>0.,"countersteer takes effect immediately")
		a.input.recover_tap = true
		a.input.steer = 0.
		a.step(1./120.,7./120.)
		expect(a.impact_slip==0. and absf(a.lane)<.00001,"no residual on reset")


func crest(c: Course,model: int) -> Vector2:
	var d := Driver.new(c,0,model,true,true)
	d.distance = c.roads[0].at(251.)
	d.road_id = 0
	d.speed = 98.
	d.input.gas = 1.
	var peak := Vector2.ZERO
	for i in 156:
		d.step(1./120.,i/120.)
		peak.x = maxf(peak.x,d.crest.height)
		peak.y = maxf(peak.y,d.crest.elapsed)
		if d.crest.launches>0 and not d.crest.active: break
	expect(peak.x>0. and peak.y>0. and not d.crest.active and not d.crest.falls,"wheel contact after crest")
	return peak


func braking(c: Course,model: int,hz: int,limit := 0.) -> float:
	var d := Driver.new(c,0,model,true,true)
	d.speed = 80.
	d.nitro = limit
	d.input.brake = 1.
	var dt := 1./hz
	for i in roundi(hz*.75): d.step(dt,(i+1)*dt)
	expect(d.speed<52. and d.speed>45.,"brake test interval")
	expect(is_equal_approx(d.nitro,d.recovered+limit) and d.nitro<=d.tank_capacity,"credit only usable charge")
	if Fleet.WEIGHT[model]>4: expect((d.regeneration>0. or d.nitro==d.tank_capacity) and d.recovered>0.,"real braking recovers NX")
	else: expect(not d.regeneration and not d.recovered,"ordinary brake on lightweight")
	var charge := d.nitro
	for i in 3*hz: d.step(dt,1.+i*dt)
	var stopped := d.nitro
	for i in hz: d.step(dt,4.+i*dt)
	expect(not d.speed and not d.regeneration and d.nitro==stopped and stopped>=charge,"no energy at rest")
	return charge-limit


func recovery(c: Course) -> void:
	var prior := 0.
	for model in [1,0,22,3]:
		var gain := braking(c,model,120)
		for hz in [60,240]: expect(absf(braking(c,model,hz)-gain)<.05,"rate-independent charge")
		print("Braking 0.75 s ",Fleet.NAMES[model],": +",snappedf(gain,.01)," NX")
		expect(gain>prior if model!=1 else gain==0.,"clean braking and weight")
		prior=gain
	expect(absf(braking(c,3,120,Driver.Dynamics.capacity(Fleet.RATINGS[3].boost)-.5)-.5)<.0001,"only the last half point fits")
	for mode in 5:
		var d := Driver.new(c,0,3,true,true)
		d.speed=80.
		d.input.brake=1.
		match mode:
			0: d.input.brake=0.
			1: d.input.drift=true
			2: d.input.boost=true
			3: d.collision=.6
			4:
				d.steering_help=3
				d.heading=.15
				d.input.gas=1.
				d.input.brake=0.
		for i in 28: d.step(1./120.,(i+1)/120.)
		expect(d.recovered==0. and d.regeneration==0.,"no charge from coasting, drifting, jets, crashes or steering help")


func _initialize() -> void:
	Profile.testing = true
	Profile.loaded = true
	Profile.steering.fill(0)
	var bench := Lab.straight()
	var cloud := Course.new(1)
	recovery(bench)
	settled_contact(bench)
	var small := Vector2.ZERO
	var large := Vector2.ZERO
	var counts := Vector2i.ZERO
	var contact := {}
	var specs := {}
	for model in Fleet.NAMES.size():
		if model<35:
			expect(not specs.has(Fleet.RATINGS[model]),"different base performance for each chassis")
			specs[Fleet.RATINGS[model]] = true
		turn_sweep(bench,model)
		var weight: int = Fleet.WEIGHT[model]
		var hit := struck(bench,model)
		contact[weight] = hit
		var jump := crest(cloud,model)
		if weight<=2:
			small+=jump
			counts.x+=1
		if weight>=6:
			large+=jump
			counts.y+=1
	for i in range(2,8):
		var light: Vector3 = contact[i-1]
		var heavy: Vector3 = contact[i]
		expect(heavy.x<light.x and heavy.y<light.y and heavy.z>light.z,"less displacement AND speed transfer at every higher weight")
	small/=counts.x
	large/=counts.y
	expect(small.x>large.x*1.25 and small.y>large.y*1.10,"more lift on the same crest for light bodies")
	print("Light vs heavy, crest peak (m, s): ",small," vs ",large)
	print("Side impact from same Reefline GT (displacement m, lateral m/s, mass): ",contact[1]," vs ",contact[7])
	print("Chassis ",sweep," drift samples, maximum rate ",largest,", ",checks," checks, ",failures," failures")
	quit(int(failures>0))
