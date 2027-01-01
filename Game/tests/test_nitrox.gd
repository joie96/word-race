extends SceneTree
## Exercise the same accelerator, boost and brakes available to the player.
## Every landing is reached by driving from the original approach.
const Pilot = preload("res://tests/pilot.gd")
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Vehicle = preload("res://race/vehicle.gd")
const Profile = preload("res://core/profile.gd")
const CASES := ["coast","tap","tank","held","air","short","medium","late","ramp"]
var checks := 0
var bad := 0
var assisted := 0
var standard := 0
var minor := 0
var stacked := 0
var trials := 0
var advised := 0
var samples := 0
var peak := 0.
var same_deck := 0
var trace := false


func expect(test: bool,label: String) -> void:
	checks += 1
	if test: return
	if bad<14: push_error(label)
	bad += 1


func manual(c: Course,index: int,hz: int) -> void:
	var d := Driver.new(c,0,index,true,true)
	var label := "%s %d Hz "%[Vehicle.NAMES[index],hz]
	var dt := 1./hz
	var cost := 37.5/d.boost_factor
	expect(is_equal_approx(d.jet_cost(),cost) and is_equal_approx(d.thrust_rate(),2.03*d.boost_factor),label+"fuel and launch rate")
	expect(is_equal_approx(d.jet_limit(),d.vmax+20.5*d.boost_factor),label+"speed ceiling")
	d.speed = 0.
	expect(d.jet_force()==74.,label+"initial thrust")
	d.speed = d.vmax*1.25
	expect(d.jet_force()==38.,label+"high-speed thrust")
	d.input.gas = 1.
	d.speed = 47.
	d.input.boost = true
	expect(d.nitro==28. and d.can_boost(),label+"grid reserve")
	d.nitro = 0.
	d.step(dt,dt)
	expect(d.nitro==0. and not d.boosting and not d.can_boost(),label+"empty tank")
	var ring_nx := 2.375*d.charge_rate
	d.collect(0)
	d.collect(0)
	expect(d.can_boost() and d.nitro==ring_nx,label+"one ring, no double credit")
	var before := d.speed
	d.step(dt,dt*2.)
	expect(d.boosting and d.speed>before+.1 and is_equal_approx(d.nitro,ring_nx-dt*cost),label+"one tick")
	d.input.boost = false
	var reserve := d.nitro
	for tick in hz/5: d.step(dt,dt*(3+tick))
	expect(not d.boosting and d.nitro==reserve and is_equal_approx(d.boost_seconds,dt),label+"release stops consumption")
	d.input.boost = true
	for tick in hz/4: d.step(dt,.3+tick*dt)
	expect(not d.boosting and not d.can_boost() and is_equal_approx(d.boost_seconds,ring_nx/cost),label+"exhaust partial")
	d.nitro = .00001
	var used := d.boost_seconds
	d.step(dt,.61)
	expect(d.nitro==0. and d.boosting and d.boost_ratio>0. and d.boost_ratio<.01,label+"last drop")
	expect(absf(d.boost_seconds-used-.00001/cost)<1e-8,label+"partial tick")
	d.collect(1)
	d.step(dt,.63)
	expect(d.boosting and d.nitro<ring_nx and d.nitro>0.,label+"recharge while held")
	d.nitro = d.tank_capacity
	d.step(dt,.65)
	expect(d.boosting and d.nitro>d.tank_capacity-1. and d.nitro<d.tank_capacity,label+"no full tank latch")
	d.pad_time = .36
	reserve = d.nitro
	d.step(dt,.67)
	expect(d.boosting and d.boost_used==0. and d.nitro==reserve,label+"pad is free")


# Identical guard contacts with and without a short burst. Use the actual
# damage response including the shared spark and vibration cooldown.
func recovery() -> void:
	var c := preload("res://tests/lab.gd").straight()
	var gains := Vector2(INF,0.)
	var decay := Vector2(INF,0.)
	for model in Vehicle.NAMES.size():
		for hz: int in [60,120,240]:
			var dt := 1./hz
			var a := Driver.new(c,0,model,true,true)
			var b := Driver.new(c,1,model,false,true)
			var label := "%s %d Hz "%[Vehicle.NAMES[model],hz]
			for d in [a,b]:
				d.distance = 115.
				d.input.gas = 1.
				d.speed = 80.
				d.lateral_speed = 16.
				d.lane = d.guard_contact(d.road(),115.,1.).x+.08
				d._confine(d.road(),115.,dt)
			var struck := a.speed
			expect(struck==b.speed and struck<69. and struck>60. and b.rail_contacts==1,label+"guard reduces speed")
			b.input.boost = true
			for i in hz/4:
				a.step(dt,(i+1)*dt)
				b.step(dt,(i+1)*dt)
			var advantage := (b.speed-a.speed)*3.6
			expect(advantage>34. and b.nitro>0. and b.nitro<24.,label+"useful partial refill acceleration")
			gains.x=minf(gains.x,advantage)
			gains.y=maxf(gains.y,advantage)
			var d := Driver.new(c,0,model,true,true)
			d.distance = 115.
			d.nitro = d.tank_capacity
			d.input.gas = 1.
			d.input.boost = true
			d.speed = d.vmax
			for i in hz: d.step(dt,(i+1)*dt)
			expect(is_equal_approx(d.speed,d.jet_limit()),label+"rated boost limit")
			var charge := d.nitro
			d.input.boost = false
			for tick in hz*4:
				var v := d.speed
				d.step(dt,1.+(tick+1)*dt)
				if d.speed<d.vmax+3.:
					var time := (tick+1)*dt
					decay.x=minf(decay.x,time)
					decay.y=maxf(decay.y,time)
					break
				expect(v>d.speed and v-d.speed<39.*dt,label+"progressive coast without a speed cut")
			expect(d.speed<d.vmax+3. and d.speed>d.vmax and d.nitro==charge,label+"return to cruising with no hidden consumption")
	print("Jet advantage (km/h) after 250 ms ",gains,", return to within 3 m/s of rated speed (s) ",decay)
	expect(decay.x>.45 and decay.y<2.1,"Brief overrun across all chassis")


func fly(c: Course,r: Course.Road,scenario: String,hz: int) -> Driver:
	var dt := 1./hz
	c.start_switches(true)
	var d := Driver.new(c,0,1,true,true)
	d.road_id = r.id
	d.distance = r.at(maxf(2.,r.length-52.))
	d.speed = 76.
	d.nitro = 1. if scenario=="tank" else d.tank_capacity
	d.input.gas = 1.
	d.steering_help = 0
	var label := "%s %d %s %d "%[c.KEYS[c.id],r.id,scenario,hz]
	var initial := d.nitro
	var credit := 0.
	var previous := d.pose().origin
	var age := -1
	var pulse := roundi(.36*hz)
	var late := roundi(.81*hz)
	var duration := 0.
	var monotonic := true
	var budget := true
	var events := 0
	var paid_air := 0.
	for tick in 7*hz:
		var s := d.road().local_m(d.distance)
		d.input.steer = d.aim_at(d.road(),s,0.) if age<0 else 0.
		match scenario:
			"tap": d.input.boost = age<0 and r.length-s<4.
			"tank","held": d.input.boost = true
			"air": d.input.boost = age>=0
			"short": d.input.boost = age>=0 and age<roundi(hz*.18)
			"medium": d.input.boost = age>=0 and age<pulse
			"late": d.input.boost = age>=late and age<late+pulse
			"ramp": d.input.boost = age<0
			"resume": d.input.boost = age in [0,1,7,9,38,77,128]
			_: d.input.boost = false
		var distance := d.ranked_distance
		var prior := d.nitro
		var wheels := d.wheels
		var on := d.boosting
		var phase := d.flight
		d.step(dt,(tick+1)*dt)
		# Wheels are collected before the metered thrust step.
		credit += minf(13.*d.charge_rate*(d.wheels-wheels),d.tank_capacity-prior)
		if d.boosting and not on: events += 1
		if not d.input.boost and d.nitro+.0001<prior: budget = false
		if d.input.boost and prior>0. and not d.boosting: budget = false
		if age>=0: paid_air += d.boost_used
		if d.ranked_distance<distance-.02 or (d.flight>=0. and d.flight<phase): monotonic = false
		var position := d.pose().origin
		peak = maxf(peak,position.distance_to(previous)*hz/120.)
		previous = position
		samples += 1
		if d.flight>=0.: age+=1
		elif age>=0:
			duration = d.air_time
			break
	trials += 1
	expect(d.air.safe and d.missed_jumps==0 and d.flight<0. and d.road().height==0.,label+"safe touch")
	expect(d.air_count==1 and duration>1.1 and duration<3.6 and d.jump.rate_high>d.jump.rate_low,label+"duration and thrust")
	expect(monotonic and d.jump.travelled>=d.jump.short_m,label+"continuous progress")
	expect(budget and absf(paid_air-d.jump.effort)<.00001,label+"live boost")
	var cost := 37.5/d.boost_factor
	var spent := initial+credit-d.nitro
	expect(absf(spent-d.boost_seconds*cost)<.001,label+"metered fuel")
	if scenario in ["held","air","ramp"]:
		expect(d.launch_long and d.boost_jump and d.road()==d.jump.upper,label+"cleared far edge")
	elif scenario in ["coast","tank","tap","short","medium","late"]:
		expect(not d.launch_long and d.road()==d.jump.lower,label+"landed short")
	if scenario=="tank": expect(d.nitro==0. and d.boost_seconds>0.,label+"no threshold")
	if scenario=="resume": expect(events==6 and paid_air>=6.9*dt,label+"repeated taps")
	if scenario=="air": expect(paid_air>1. and paid_air==d.boost_seconds,label+"charged after launch")
	if trace or (c.id==0 and r.id==0 and hz==120):
		print(label,"spent %.2f NX, t %.3f, travelled %.2f m, deck %d, station %.2f m, upper "%[spent,duration,d.jump.travelled,d.road_id,d.jump.contact],d.launch_long)
	return d


# Use a fixed reaction delay. Start on the chosen ramp after
# the split, not between two legitimate routes at the previous fork.
func ignition(c: Course,r: Course.Road,fuel: float,delay: int) -> void:
	const DT := 1./120.
	const CARS := [0,3,20,19,33]
	var n := r.id+c.id
	c.start_switches(true)
	var d := Driver.new(c,0,CARS[n%CARS.size()],true,true)
	d.road_id = r.id
	d.distance = r.at(maxf(.02,r.length-63.))
	d.speed = [62.,75.,83.][n%3]
	d.nitro = fuel
	d.input.gas = 1.
	var label := "%s %d %d NX, response %d "%[c.KEYS[c.id],r.id,fuel,delay]
	var notice := -1
	var lip := -1
	var flashed := false
	for tick in 980:
		if d.flight<0.:
			if d.road_id!=r.id: break
			var s := r.local_m(d.distance)
			d.input.steer = d.aim_at(r,s,0.)
			if Pilot.launch_window(d,r.length-s):
				if notice<0: notice = tick
			elif notice>=0 and not d.input.boost: flashed = true
		d.input.boost = notice>=0 and tick>=notice+delay
		d.step(DT,DT*(tick+1))
		if d.flight>=0.:
			if lip<0: lip=tick
		elif lip>=0: break
	expect(notice>=0 and notice<lip and not flashed,label+"stable timing estimate before launch")
	expect(d.flight<0. and d.missed_jumps==0 and d.air_count==1,label+"reached a deck")
	expect(d.launch_long==(fuel==21.),label+"fuel still determines range")
	# A high trajectory can pass a live wheel above the ramp.
	var supplied := fuel+(13.*d.wheels+Driver.PAD_NX*d.pad_count)*d.charge_rate
	expect(d.boost_seconds>0. and absf(d.boost_seconds*d.jet_cost()+d.nitro-supplied)<.001,label+"metered fuel including pickups")
	advised+=1


func ramp(c: Course,r: Course.Road) -> void:
	if r.automatic: assisted+=1
	else: standard+=1
	if c.roads[r.exits[0]].low_flight: minor+=1
	for delay in [0,20,32]:
		for fuel in [4.,21.]: ignition(c,r,fuel,delay)
	var results := {}
	for key in CASES: results[key] = fly(c,r,key,120)
	var lower: Driver = results.coast
	var medium: Driver = results.medium
	var late: Driver = results.late
	var short: Driver = results.short
	var upper: Driver = results.air
	var label := "%s %d "%[c.KEYS[c.id],r.id]
	expect(short.jump.travelled>lower.jump.travelled+.42 and medium.jump.travelled>short.jump.travelled+.42,label+"progressive distance")
	expect(is_equal_approx(medium.boost_seconds,late.boost_seconds) and medium.jump.travelled>late.jump.travelled+.42,label+"same dose, different timing")
	expect(lower.road_id!=upper.road_id and upper.jump.travelled>lower.jump.travelled,label+"reachable endpoints")
	if upper.jump.split:
		expect(upper.jump.long_y-lower.jump.short_y>13. and not medium.jump.cleared,label+"under bridge")
		stacked+=1
	else:
		expect(lower.road().exits.has(upper.road_id),label+"continuous receiving deck")
		same_deck+=1
	# A brief air pulse at Jade Caldera fell right on the deck edge
	# with the calibrated strip. Verify both sides of that threshold
	# across fixed tick rates, as well as the normal 120 Hz cases above.
	if c.KEYS[c.id]=="vj2" and r.id==16:
		for hz in [60,240]:
			fly(c,r,"medium",hz)
			fly(c,r,"air",hz)
	if c.id==0 and r.id==0:
		for hz in [60,120,240]:
			fly(c,r,"resume",hz)
			if hz!=120:
				for key in CASES: fly(c,r,key,hz)


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.mode = Profile.QUICK
	trace = OS.get_cmdline_user_args().has("--trace")
	run.call_deferred()


func run() -> void:
	recovery()
	for i in Course.NAMES.size():
		var c := Course.new(i)
		for edge in c.roads:
			if edge.action=="ramp": ramp(c,edge)
		if i==0:
			for model in Vehicle.NAMES.size():
				for rate: int in [60,120,240]:
					manual(c,model,rate)
		await process_frame
	expect(assisted==11 and standard==47 and minor==19,"ramp inventory")
	expect(stacked==17 and same_deck==41,"landing decks")
	expect(peak<1.38,"continuous step "+str(peak))
	print("Pilot timing ",advised," launches on 58 ramps")
	print("NitroX ",trials," jumps, ",samples," samples, ",stacked," stacked / ",same_deck," continuous, peak %.3f m at 120 Hz"%peak)
	print("NitroX ",checks," checks, ",bad," failures")
	quit(int(bad>0))
