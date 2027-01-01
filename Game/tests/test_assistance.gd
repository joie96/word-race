extends SceneTree
## Throttle-only laps exercise the entire Strong controller including the
## gate state. Independent off-axis entries separate take-off and landing
## assistance from the choice of branch and the jet's range.
const Course = preload("res://race/course.gd")
const RampCoverage = preload("res://tests/ramp_coverage.gd")
const Driver = preload("res://race/driver.gd")
const Profile = preload("res://core/profile.gd")
const Air = preload("res://race/freeflight.gd")
const Lab = preload("res://tests/lab.gd")
const DT := 1./120.
var checks := 0
var bad := 0
var forks := 0
var attempts := 0
var misses := [0,0,0,0]
var sideways := [0.,0.,0.,0.]
var offsets := [0.,0.,0.,0.]
var nudges := [0,0,0,0]
var impacts := [0,0]
var laps := [0,0]
var aided_turns := [0,0,0,0]
var jumps := 0
var air_pairs := 0
var safe_turns := [0,0]
var changed_path := 0.


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if not ok:
		if bad<12: printerr("FAIL ",reason)
		bad+=1


func overrides() -> void:
	var c := Lab.straight()
	for side: float in [-1.,1.]:
		for input: float in [.00,.3,1.]:
			var d := Driver.new(c,0,3,true,true)
			d.steering_help = 3
			d.speed = 84.
			d.input.gas = 1.
			d.heading = .109*side
			d.steer = input*side
			d.input.steer = d.steer
			d.step(DT,DT)
			if input==0.: expect(d.support.yaw*side<-.4,"strong catch")
			elif input==1.: expect(is_zero_approx(d.support.yaw) and d.steering_rate*side>0.,"full manual override")
			else: expect(absf(d.support.yaw)>.2,"partial input")
	for level in 4:
		for hz: int in [60,120,240]:
			var residual := INF
			for mode in 3:
				var air := Air.new()
				var start := .602 if mode!=1 else 2.826
				air.rotation = Quaternion(Vector3.FORWARD,start)
				if mode==2: air.omega.x = 2.
				for i in hz: air.steady(1./hz,level,Basis.IDENTITY,1.,1.-float(i)/hz)
				var error := Vector3.UP.angle_to(air.rotation*Vector3.UP)
				if mode==0: residual=error
				else: expect(absf(error-start)<.001,"inverted or active spin is left alone")
				expect(air.travel==Vector2.ZERO and air.integral==Vector2.ZERO,"no trick or free angular credit")
			expect(absf(residual-[.602,.513,.352,.206][level])<.033,"stabilisation %d Hz level %d: %.3f"%[hz,level,residual])


func rotations() -> void:
	# Release early in all eight directions. Each level must add some
	# leeway, never initiate a turn, force a direction or jump the threshold.
	for level in 4:
		for hz: int in [60,120,240]:
			var dt := 1./hz
			for code in [-4,-3,-2,-1,1,2,3,4]:
				var vec := Air.vector_for(code)
				var rate := (vec*Vector2(Air.ROLL_RATE,Air.PITCH_RATE)).length()
				for degrees: int in [0,180,255,290,315,331,360]:
					var turn := Air.new()
					var count := 0
					var ticks := deg_to_rad(degrees)*hz/rate
					var largest := 0.
					for frame in int(hz*1.7):
						var last := turn.rotation
						var axes := vec*clampf(ticks-frame,0.,1.)
						var done := turn.advance(dt,axes.x,-axes.y,level)
						largest=maxf(largest,turn.rotation.angle_to(last))
						if done:
							expect(done==code and turn.integral.length()>=Air.TURN-.00001,"physical turn in original direction")
							count+=1
					var required: int = [360,331,315,290][level]
					expect(count==int(degrees>=required),"level %d, %d Hz, %d deg, direction %d, got %d"%[level,hz,degrees,code,count])
					expect(largest<=(maxf(Air.ROLL_RATE,Air.PITCH_RATE)+.09)*dt,"no snapping on release")
					if degrees<360: aided_turns[level]+=count
				var manual := Air.new()
				var assisted := Air.new()
				var matches := true
				for frame in hz*2:
					var axes := vec if frame<hz*.67 else -vec
					manual.advance(dt,axes.x,-axes.y,0)
					assisted.advance(dt,axes.x,-axes.y,level)
					if assisted.rotation!=manual.rotation or assisted.omega!=manual.omega: matches=false
				expect(matches,"stick always wins on reversal")
	print("Early releases finished across all eight directions at 60/120/240 Hz ",aided_turns)


func route(c: Course,r: Course.Road) -> void:
	# Set the car on the requested side of an open split with full steering
	# and verify the actual movement in the final metres, not just choice().
	for side: float in [-1.,1.]:
		var d := Driver.new(c,0,0,true,true)
		d.steering_help=3
		d.road_id = r.id
		d.distance = r.at(maxf(0.,r.length-2.8))
		d.lane = side*3.4
		d.speed = 71.
		d.input.steer = side
		d.input.gas = 1.
		var wanted := r.choice(d.lane)
		if c.permitted(r,wanted,0.)!=wanted: continue
		for i in 12:
			d.step(DT,(i+1)*DT)
			if d.road_id!=r.id: break
		expect(d.road_id==wanted,"branch %d:%d %d expected %d got %d"%[c.id,r.id,side,wanted,d.road_id])
		forks+=1


func lap(c: Course,model: int,jet: int) -> void:
	c.start_switches(false)
	var d := Driver.new(c,0,model,true,true)
	d.steering_help=3
	d.input.gas=1.
	d.input.boost = jet==1
	var name := "track %d model %d jet %d"%[c.id,model,jet]
	var brakes_or_drift := false
	var limited := false
	var untouched := true
	for i in 20000:
		if jet: d.nitro = d.tank_capacity
		d.step(DT,(i+1)*DT)
		if d.brake_load>0. or d.drift or d.slide>0. or d.drift_catch>0. or d.recovered>0.: brakes_or_drift=true
		if jet and d.boost_ratio<.99999: limited=true
		if d.finish>0.: break
		if d.input.steer!=0. or d.input.brake!=0. or d.input.gas!=1. or d.input.drift or d.input.boost!=bool(jet): untouched=false
	expect(d.finish>0. and d.finish<145.,name+" finish at %.3f"%d.finish)
	expect(not d.missed_jumps and not d.crest.falls,name+" stay on deck")
	expect(untouched,name+" driver input untouched")
	expect(not limited,name+" full thrust on request")
	expect(not brakes_or_drift,name+" no autonomous brake or handbrake")
	laps[jet]+=1
	impacts[jet]+=d.rail_contacts
	jumps+=d.air_count


func ramp(c: Course,r: Course.Road,level: int,side: float,nx: bool) -> void:
	var d := Driver.new(c,0,0,true,true)
	d.steering_help=level
	var entry := minf(r.length-.5,maxf(maxf(r.common.x,r.common.y)+.07,r.length-62.))
	d.road_id = r.id
	d.distance = r.at(entry)
	d.speed = 85.
	d.lane = 3.1*side
	d.heading = .086*side
	d.lateral_speed = 5.2*side
	d.input.gas = 1.
	d.input.boost = nx
	d.nitro = d.tank_capacity
	var started := false
	var jet_ok := true
	for j in 970:
		var fuel := d.nitro
		var air := d.flight>=0.
		d.step(DT,(j+1)*DT)
		if nx and air and fuel>1. and d.boost_ratio<.999: jet_ok=false
		if not started and d.flight>=0.:
			started=true
			sideways[level]+=absf(d.lateral_speed)
		if started and d.flight<0.: break
	var name := "ramp %d:%d level%d side%d jet%d"%[c.track_id,r.id,level,side,int(nx)]
	expect(started and d.flight<0.,name+" flight")
	expect(jet_ok and (nx or d.boost_seconds==0.),name+" jet")
	expect(not d.combos and not d.tricks and d.cells==0,name+" no auto-tricks")
	if level==3 and nx: expect(d.launch_long,name+" upper deck")
	if level==3 and not nx: expect(not d.launch_long,name+" lower deck")
	offsets[level]+=absf(d.lane)
	misses[level]+=d.missed_jumps
	nudges[level]+=d.rail_contacts
	if level==0: attempts+=1


func released_roll(c: Course,r: Course.Road,jet: bool) -> void:
	# Set the aid only after both cars leave the lip. Give both the
	# same short turn and the same fuel, then compare actual flight paths.
	# Separate time-trial pickups. A shared wheel could otherwise only
	# refill the first car, masking thrust parity when the tank runs dry.
	c.start_switches(true,2)
	var raw := Driver.new(c,0,1,true,true)
	var helped := Driver.new(c,1,1,true,true)
	var phase := 0
	var dir := -1. if jet else 1.
	var frames := deg_to_rad(290.)/Air.ROLL_RATE/DT
	for d: Driver in [raw,helped]:
		d.distance=r.at(r.length-5.)
		d.road_id=r.id
		d.speed=74.
		d.nitro = d.tank_capacity
		d.launch_reserve=1.38 if jet else 0.
		d.steering_help=0
		d.input.gas=1.
		d.input.boost=jet
	for i in 630:
		if raw.flight>=0.:
			helped.steering_help=3
			raw.input.roll=dir*clampf(frames-phase,0.,1.)
			helped.input.roll=raw.input.roll
			phase+=1
		raw.step(DT,(i+1)*DT)
		helped.step(DT,(i+1)*DT)
		if raw.road_id!=helped.road_id or raw.flight!=helped.flight:
			expect(false,"assistance changed branch or airtime")
			return
		if raw.flight>=0.:
			changed_path=maxf(changed_path,raw.pose().origin.distance_to(helped.pose().origin))
		elif phase>0: break
	var tag := "ramp %d:%d jet%d"%[c.track_id,r.id,int(jet)]
	expect(phase>90 and raw.landed>0. and helped.landed>0.,tag+" both landed")
	expect(raw.tricks==0 and helped.tricks==1 and helped.air.safe,tag+" only Strong finishes the released roll")
	expect(helped.boost_seconds==raw.boost_seconds and helped.launch_long==raw.launch_long and helped.wheels==raw.wheels,tag+" identical thrust")
	safe_turns[0]+=int(raw.air.safe)
	safe_turns[1]+=int(helped.air.safe)
	air_pairs+=1


func _initialize() -> void:
	Profile.testing = true
	Profile.loaded = true
	Profile.laps = 1
	Profile.mode = Profile.TRIAL
	run.call_deferred()


func run() -> void:
	overrides()
	rotations()
	var fleet := OS.get_cmdline_user_args().has("--fleet")
	# Exercise all new ramps independently of the 15 full classic laps.
	var tour:="--tour-ramps" in OS.get_cmdline_user_args()
	var ramps:=0
	for id in (Course.Tour.ACTIVE if tour else range(Course.NAMES.size())):
		if tour and id<Course.Tour.FIRST: continue
		var c:=Course.new(id)
		Profile.track=id
		if not tour:
			for m in (range(37) if fleet else [0,18]):
				for jet in 2: lap(c,m,jet)
		c.start_switches(true)
		var previous:=ramps
		for r in c.roads:
			if not tour and r.action=="fork": route(c,r)
			if r.action!="ramp": continue
			ramps+=1
			for jet in [false,true]: released_roll(c,r,jet)
			for level in 4:
				for side in [-1.,1.]:
					for nx in [true,false]:
						ramp(c,r,level,side,nx)
		expect(RampCoverage.complete(c,ramps-previous),"Both approach paths on track %d"%id)
		await process_frame
	print("Released roll pairs ",air_pairs,", safe landings ",safe_turns,", path difference ",changed_path," m")
	expect(ramps==(RampCoverage.EXTRA if tour else RampCoverage.CLASSIC) and air_pairs==2*ramps and changed_path<.00001,"jump coverage and unchanged flight path")
	expect((tour or forks>90) and attempts==4*ramps,"splits and ramp coverage")
	for level in range(1,4):
		# Once contacts have reached zero they must stay there. Heading
		# and lateral position still distinguish the stronger settings.
		expect(offsets[level]<offsets[level-1] and sideways[level]<sideways[level-1],"progressively straighter approach")
		expect(nudges[level]<nudges[level-1] or (tour and nudges[level]==0),"ramp protection")
		expect(misses[level]<=misses[level-1],"landing safety")
	expect(misses[3]==0 and sideways[3]<sideways[0]*.37 and offsets[3]<offsets[0]*.58,"straight departure")
	# Strong uses the driver's available steering lock and tyre grip.
	# Excess entry speed must still allow the car to hit the outside rail.
	if not tour:
		expect(impacts[0]<laps[0]*6.4 and impacts[1]<laps[1]*14.8,"correction before tight corners")
		expect(impacts[1]>impacts[0] and jumps>=laps[0]*2,"no automatic speed control, ramp coverage")
	if not tour: print("Strong assist: laps ",laps,", rail contacts ",impacts,", ramps ",jumps,", driver-chosen exits ",forks)
	print("Off-axis take-offs per level ",attempts,", summed lateral speeds ",sideways,", absolute offsets ",offsets,", contacts ",nudges,", misses ",misses)
	print("Assistance ",checks," checks, ",bad," failures")
	quit(1 if bad else 0)
