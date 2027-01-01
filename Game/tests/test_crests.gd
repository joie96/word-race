extends SceneTree
## Drive from the road, without injecting a flight state or a vertical impulse.
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Profile = preload("res://core/profile.gd")
const Impact = preload("res://race/impact.gd")
var checks := 0
var failed := 0
var launches := 0
var falls := 0
var rescued := 0
var longest := 0.
var highest := 0.
var pair_error := 0.
var samples := 0


func expect(ok: bool,reason: String) -> void:
	checks += 1
	if ok: return
	if failed<10: push_error(reason)
	failed += 1


func car(c: Course,r: int,s: float,speed: float) -> Driver:
	var d := Driver.new(c,0,1,true,true)
	d.steering_help = 0
	d.road_id = r
	d.distance = c.roads[r].at(s)
	d.speed = speed
	d.input.gas = 1.
	return d


func compare(c: Course,hz: int,speed: float,jet: bool) -> float:
	var a := car(c,0,251.,speed)
	var b := car(c,0,251.,speed)
	var reference := car(c,0,251.,speed)
	var dt := 1./hz
	var label := "%d Hz, %.1f, jet %s "%[hz,speed,jet]
	var peak := 0.
	var angle := 0.
	var count := 0
	var used := 0.
	var lead := 0.
	var first := -1.
	for i in hz*2:
		var flying := a.crest.active
		if flying:
			count += 1
			a.input.gas = 0.
			a.input.brake = 1.
			a.input.steer = 1.
			a.input.roll = 1.
			a.input.flip = 1.
			a.input.drift = true
			b.input.steer = -1.
			b.input.roll = -1.
			b.input.flip = -1.
			b.input.brake = 0.
			a.input.boost = jet
			b.input.boost = jet
		for d: Driver in [a,b,reference]: d.step(dt,(i+1)*dt)
		if a.crest.active:
			if first<0.: first = a.nitro
			if flying: used += a.boost_used
			peak = maxf(peak,a.crest.height)
			lead = maxf(lead,a.distance-reference.distance)
			samples += 1
			pair_error = maxf(pair_error,a.pose().origin.distance_to(b.pose().origin))
			var ax := a.body_frame().basis.get_rotation_quaternion()
			var bx := b.body_frame().basis.get_rotation_quaternion()
			angle = maxf(angle,ax.angle_to(bx))
			var surface := a.road().sample(a.road().local_m(a.distance),a.lane)
			var clear := surface.affine_inverse()*a.pose().origin
			expect(absf(clear.y-a.crest.height)<.001,label+"centre height")
			expect(a.air_controls() and a.air_count==0 and a.flight<0. and not a.jump.active,label+"no ramp combo")
			expect(not a.drift and not b.drift and a.speed==b.speed and a.nitro==b.nitro,label+"no tyre force")
			expect(a.crest.active==b.crest.active,label+"same contact")
			if jet and flying: expect(a.boosting,label+"boost")
		if flying and not a.crest.active:
			expect(not b.crest.active and not a.air_controls() and a.heave_velocity<0.,label+"tyres recover")
			expect(a.air_count==0 and a.tricks==0 and a.combos==0,label+"no bonuses")
			break
		if a.distance>c.roads[0].at(308.): break
	if speed<30.:
		expect(count==0 and peak==0.,label+"no slow motion hop")
		return 0.
	expect(a.crest.launches==1 and peak>.035 and count*dt<.58,label+"natural hop")
	expect(angle>.055,label+"attitude depends on stick")
	expect(used>0. and lead>.1 and a.nitro<first if jet else used==0. and lead==0. and a.nitro==first,label+"jet momentum")
	print(label,"height %.3f m, time %.3f s, jet gain %.3f m"%[peak,count*dt,lead])
	return peak


func outside(c: Course,hz: int,fast: bool) -> void:
	# The same sideways run at a lower speed touches the actual guard.
	var d := car(c,2,1151.,98. if fast else 54.)
	d.lane = .75
	d.lateral_speed = 20.
	d.heading = asin(d.lateral_speed/(d.speed*Driver.Dynamics.ROAD_RATE))
	var label := "%d Hz, hard lateral run, fast %s "%[hz,fast]
	var first := -1.
	var anchor := 0.
	var drop := 0.
	var initial := Vector3.ZERO
	var dt := 1./hz
	for i in hz*3:
		var time := (i+1)*dt
		d.step(dt,time)
		if d.missed_time>0.:
			if first<0.:
				first = time
				anchor = d.distance
				initial = d.body_frame().origin
			expect(d.distance==anchor and d.road_id==2,label+"no free progress")
			drop = maxf(drop,initial.y-d.body_frame().origin.y)
		elif first>=0.:
			expect(absf(time-first-Driver.FALL_TIME)<dt+.001,label+"automatic recovery delay")
			expect(d.road_id==2 and d.distance==anchor and d.lane==0. and d.heading==0. and d.lateral_speed==0.,label+"same road")
			expect(d.reentry>0. and d.reset_cooldown>0. and d.recovery_alpha()>.99 and d.fall_clearance==0.,label+"re-entry")
			var point := d.body_frame().origin
			expect(point.distance_to(d.road().sample(d.road().local_m(anchor)).origin)<.02,label+"deck contact")
			for j in hz: d.step(dt,time+(j+1)*dt)
			expect(d.distance>anchor+16. and d.reentry==0. and d.missed_time==0. and d.crest.falls==1,label+"drive on")
			rescued += 1
			break
		elif not fast and d.rail_contacts>0: break
	expect(d.missed_jumps==0 and d.air_count==0,label+"independent of ramp")
	if fast: expect(first>0. and drop>7. and d.crest.falls==1,label+"cleared guard")
	else: expect(d.crest.falls==0 and d.rail_contacts>0,label+"guard caught car")


func lap(c: Course) -> void:
	var dt := 1./120.
	var d := car(c,c.first,0.,0.)
	var time := 0.
	var air := 0.
	var label: String = c.KEYS[c.id]
	for i in 120*195:
		var r := d.road()
		var s := r.local_m(d.distance)
		if d.flight<0. and (i%9==0 or d.crest.active):
			d.input.steer = d.aim_at(r,s,0.,dt*9)
		var prev := d.crest.active
		time += dt
		d.step(dt,time)
		if d.crest.active:
			air += dt
			highest = maxf(highest,d.crest.height)
			longest = maxf(longest,d.crest.elapsed)
			expect(d.crest.height>0. and d.crest.height<1.09 and d.crest.elapsed<.57,label+"light flight")
			expect(d.flight<0. and not r.height and r.on_ramp(s)==0. and not d.wall_ride,label+"unmarked crest")
			expect(d.body_frame().is_finite() and Impact.air_velocity(d,d.pose().basis).is_finite(),label+"contact geometry")
		elif prev: expect(d.crest.height==0. and d.crest.vertical==0.,label+"tyres back down")
		if d.finish>0.: break
	print(label," lap %.2f s, %d hops, %.2f s off wheels, %d falls"%[d.finish,d.crest.launches,air,d.crest.falls])
	expect(d.finish>0. and d.crest.launches>0 and air<d.finish*.08,label+"frequency")
	expect(d.crest.falls==0 and d.missed_jumps==0,label+"stay on the course")
	launches += d.crest.launches
	falls += d.crest.falls


func _initialize() -> void:
	Profile.testing = true
	Profile.loaded = true
	Profile.laps = 1
	Profile.mode = Profile.TRIAL
	run.call_deferred()


func run() -> void:
	var cloud := Course.new(1)
	var orbit := Course.new(2)
	for hz in [60,120,240]:
		compare(cloud,hz,21.,false)
		var normal := compare(cloud,hz,69.,false)
		var fast := compare(cloud,hz,98.,false)
		expect(fast>normal+.08,"Speed controls crest at %d Hz"%hz)
		compare(cloud,hz,69.,true)
		outside(orbit,hz,false)
		outside(orbit,hz,true)
	expect(rescued==3 and samples>120 and pair_error<.0001,"Air input invariance and automatic rescue")
	for i in Course.NAMES.size():
		var c := Course.new(i)
		c.start_switches(true)
		lap(c)
		await process_frame
	print("Crests ",launches," in 15 laps, ",falls," falls, ",rescued," forced recoveries, %.3f m, %.3f s"%[highest,longest])
	print("Crest control pairs ",samples," samples, max deviation ",pair_error," m")
	print("Crests ",checks," checks, ",failed," failures")
	quit(int(failed>0))
