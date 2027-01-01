extends SceneTree
## Actual ramp launches, button input and tyre contacts at different rates.
const Driver = preload("res://race/driver.gd")
const Course = preload("res://race/course.gd")
const Profile = preload("res://core/profile.gd")
const Flight = preload("res://race/freeflight.gd")
var checks := 0
var bad := 0
var npc_safe := 0
var npc_count := 0
var npc_idle := 0
var npc_peak := 0.
var largest_motion := 0.
var baseline := Vector2.ZERO


func expect(value: bool,caption: String) -> void:
	checks+=1
	if not value:
		bad+=1
		if bad<15: push_error(caption)


func takeoff(c: Course,road: Course.Road,index: int,human: bool,dt: float,launch_speed := 76.,offset := 0.) -> Driver:
	var d := Driver.new(c,index,1,human,true)
	d.road_id = road.id
	d.distance = road.at(road.length-9.)
	d.input.gas = 1.
	d.input.boost = true
	d.speed = launch_speed
	d.heading = offset
	d.lateral_speed = launch_speed*Driver.Dynamics.ROAD_RATE*sin(offset)
	d.nitro = d.tank_capacity
	d.steering_help = 0
	for i in 200:
		d.step(dt,1.+i*dt)
		if d.flight>=0.: break
	expect(d.flight>=0.,"Reached the lip")
	return d


func flight(c: Course,style: String,hz: int) -> Driver:
	var dt := 1./hz
	var d := takeoff(c,c.roads[0],0,true,dt,76.,.268 if style=="miss" else (.087 if style=="bank" else 0.))
	var moved := 0.
	var view := d.body_frame()
	var pose := d.pose()
	var t := 0.
	var release := 0.
	var largest := 0.
	var flipped := false
	var health := true
	var has_roll := false
	var has_pitch := false
	var available := 0.
	# Hold full input for the nearest whole number of ticks needed for
	# the intended attitude. Hard-coded seconds change a roof landing into
	# a different manoeuvre whenever angular velocity is tuned.
	var tick:=0
	var roll:=roundi(TAU*hz/Flight.ROLL_RATE)
	var pitch:=roundi(TAU*hz/Flight.PITCH_RATE)
	var counter:=roundi(deg_to_rad(126.)*hz/Flight.ROLL_RATE)
	var pair:=roundi(2.*TAU*hz/Flight.ROLL_RATE)
	var bank:=roundi(deg_to_rad(390.)*hz/Flight.ROLL_RATE)
	var roof:=roundi(deg_to_rad(540.)*hz/Flight.ROLL_RATE)
	var next_axis:=pitch+roundi(.14*hz)
	while t<3. and d.flight>=0.:
		var step:=tick-roundi(.10*hz)
		tick+=1
		d.input.steer = 0.
		d.input.roll = 0.
		d.input.flip = 0.
		d.input.boost = false
		d.input.drift = false
		d.input.boost = t>.72
		match style:
			"flick": d.input.roll = float(t>=.1 and t<.159)
			"counter": d.input.roll = float(step>=0 and step<counter)-float(step>=counter and step<counter*2)
			"two": d.input.roll = float(step>=0 and step<pair)
			"bank": d.input.roll = float(step>=0 and step<bank)
			"crash": d.input.roll = float(step>=0 and step<roof)
			"both":
				d.input.flip = .47 if t>=.1 and t<.48 else 0.
				d.input.roll = .56 if t>=.1 and t<.48 else 0.
			"steer": d.input.steer = .67 if t>.28 and t<.55 else 0.
			"miss": d.input.steer = 1.
			"late": d.input.roll = .68 if d.air_time-t<.125 else 0.
			"pitch": d.input.flip = float(step>=0 and step<pitch)
			"mixed":
				d.input.flip = float(step>=0 and step<pitch)
				d.input.roll = -float(step>=next_axis and step<next_axis+roll)
		if style=="flick" and t>=.16 and release==0.: release = d.air.integral.x
		available = d.nitro
		d.step(dt,2.+t)
		var actual := d.body_frame()
		var basis := d.air.rotation
		flipped = flipped or (basis*Vector3.UP).y<-.5
		has_roll = has_roll or absf((basis*Vector3.UP).x)>.291
		has_pitch = has_pitch or absf((basis*Vector3.UP).z)>.291
		var angle := view.basis.get_rotation_quaternion().angle_to(actual.basis.get_rotation_quaternion())
		largest = maxf(largest,angle)
		health = health and actual.is_finite() and d.pose().is_finite()
		moved = maxf(moved,pose.origin.distance_to(d.pose().origin))
		pose = d.pose()
		view = actual
		t+=dt
	var label := "%s %d "%[style,hz]
	expect(health and d.flight<0. and d.air_count==1,label+"complete flight")
	expect(largest<.084*120./hz and moved<2.36*120./hz,label+"continuous pose %.3f step %.3f"%[largest,moved])
	largest_motion = maxf(largest_motion,largest)
	if OS.get_cmdline_user_args().has("--trace"):
		print(label," t %.2f lane %.3f heading %.3f tilt %.2f speed %.1f turns %d combo %d delta %.3f"%[t,d.lane,d.heading,rad_to_deg(d.air.impact_angle),d.speed,d.tricks,d.combos,largest])
	if style=="idle": baseline = Vector2(d.heading,d.lane)
	var angles:={"two":Vector2(720.,0.),"bank":Vector2(390.,0.),"crash":Vector2(540.,0.),
			"pitch":Vector2(0.,-360.),"mixed":Vector2(-360.,-360.)}
	if angles.has(style):
		var difference:Vector2=(d.air.integral-angles[style]*(PI/180.)).abs()
		expect(difference.x<=Flight.ROLL_RATE*.501*dt+.008 and difference.y<=Flight.PITCH_RATE*.501*dt+.008,label+"intended turn "+str(difference))
	match style:
		"idle": expect(d.tricks==0 and d.combos==0 and not flipped and not has_roll and not has_pitch,label+"no automatic rotation")
		"steer": expect(Vector2(d.heading,d.lane)==baseline and d.tricks==0 and not has_roll,label+"no steering force after lift-off")
		"flick":
			expect(release>0. and d.air.integral.x>release+.13 and d.air.integral.x<.61 and d.tricks==0 and not flipped,label+"finite angular momentum")
			expect(d.air.impact_angle>.25 and d.air.safe and d.combos==0,label+"partial roll is not a trick")
		"counter": expect(absf(d.air.integral.x)<.154 and d.tricks==0 and has_roll and not flipped,label+"counter-torque")
		"two": expect(flipped and d.tricks==2 and d.combos==0,label+"two free rolls cannot satisfy a flip and roll")
		"bank":
			expect(d.air.safe and d.air.impact_angle>.34 and d.air.impact_angle<.706 and absf(d.heading)>.061,label+"diagonal touchdown")
			var fuel := maxf(0.,available-d.boost_used*37.5/d.boost_factor)
			expect(d.tricks==1 and d.combos==0 and d.sequence.earned==0 and is_equal_approx(d.nitro,fuel),label+"banked trick earns no bonus without the request")
			var front := d.body_frame().basis
			d.input.steer = 0.
			d.input.drift = false
			d.step(dt,2.+t+dt)
			expect(front.y.dot(d.body_frame().basis.y)>.993 and absf(d.heading)>.05,label+"no landing snap")
		"crash": expect(not d.air.safe and d.combos==0 and d.tricks==0 and d.air.impact_angle>2.5 and d.speed<61.,label+"bad landing loses boost")
		"both": expect(has_pitch and has_roll and d.tricks==0,label+"analogue two-axis rotation")
		"late": expect(d.air.impact_angle>.167 and d.tricks==0,label+"control in the final tenth")
		"pitch": expect(has_pitch and not has_roll and d.tricks==1 and flipped,label+"pitch only")
		"mixed": expect(d.mixed_combo and d.combos==1 and d.tricks==2 and d.air.safe,label+"sequential roll and flip")
		"miss":
			expect(d.missed_jumps==1 and d.missed_time>0. and d.combos==0,label+"launch beyond the receiving deck")
			d.input.steer = 0.
			var at_edge := d.body_frame().origin
			var previous := d.recovery_alpha()
			expect(previous>.94,label+"fade before distant scenery")
			var fade_step := 0.
			var crossed := false
			for i in hz:
				var was_falling := d.missed_time>0.
				d.step(dt,2.+t+(i+1)*dt)
				var fade := d.recovery_alpha()
				if i==roundi(.28*hz):
					expect(d.body_frame().origin.y<at_edge.y-3. and d.body_frame().origin.distance_to(at_edge)>9.,label+"continue falling")
				if was_falling and d.missed_time<=0.:
					crossed = true
					expect(fade==1. and d.reentry>.25,label+"concealed reset")
				fade_step = maxf(fade_step,absf(fade-previous))
				previous = fade
			expect(crossed and fade_step<.11 and previous<.013,label+"continuous recovery fade")
			expect(d.missed_time<=0. and absf(d.lane)<2. and d.speed>19.,label+"safe recovery")
	return d


func field(c: Course,road: Course.Road) -> void:
	# Launch six identical models from the same point at the same speed.
	# A formation of cars must diverge even without a speed difference.
	const DT := 1./120.
	var start_times := {}
	var styles := {}
	var durations := {}
	var signatures := {}
	var player := takeoff(c,road,0,true,DT)
	for k in 6:
		var d := takeoff(c,road,k,false,DT)
		var launch := d.road_id
		var first := 0
		var peaks := Vector2.ZERO
		var orientation := Quaternion.IDENTITY
		npc_peak = maxf(npc_peak,absf(d.air.lift-player.air.lift))
		expect(d.air.lift==player.air.lift and d.air_time==player.air_time and d.air_pace==player.air_pace
			and d.air.trim==player.air.trim and d.air.duration_scale==player.air.duration_scale,
			"Same takeoff physics for car %d on %s/%d"%[k,c.KEYS[c.id],road.id])
		durations[roundi(d.air_time/DT)] = true
		for i in 480:
			if d.flight<0.: break
			d.think(DT,5.+i*DT,[d])
			if first==0 and d.input.roll*d.input.roll+d.input.flip*d.input.flip>.04: first=i+1
			if d.flight<.44: orientation = d.air.rotation
			if absf(d.input.roll)>absf(peaks.x): peaks.x=d.input.roll
			if absf(d.input.flip)>absf(peaks.y): peaks.y=d.input.flip
			d.step(DT,5.+(i+1)*DT)
		var vector := (orientation*Vector3.UP).snapped(Vector3.ONE*.15)
		signatures[vector] = true
		styles[Vector2i(roundi(peaks.x),roundi(peaks.y))] = true
		if not d.tricks: npc_idle+=1
		else: start_times[first]=true
		if d.air.safe: npc_safe+=1
		npc_count+=1
		expect(d.flight<0 and d.missed_jumps==0,"%s #%d NPC %d missed landing at %.3f"%[c.KEYS[c.id],launch,k,d.lane])
	var label := "%s #%d "%[c.KEYS[c.id],road.id]
	expect(styles.size()>=4 and signatures.size()>=4,label+"diversity %d directions %d attitudes"%[styles.size(),signatures.size()])
	expect(start_times.size()>=2,label+"individual timing of the tricks")
	expect(durations.size()==1,label+"identical duration at equal launch speed and power")


# Compare identical approaches to a flat part of the track. Only the
# landing angle or distance outside the deck is allowed to change.
func landing_load(c: Course) -> void:
	var road := c.roads[0]
	var s := road.length*.4
	var last_speed := INF
	var last_rate := INF
	for angle in [.06,.78,1.1,1.65,2.4,PI]:
		var d := Driver.new(c,0,1,true,true)
		d.road_id = road.id
		d.distance = road.at(s)
		d.lane = 0.
		d.speed = 80.
		d.air_pace = 80.
		d.air_rate = 65.
		d.air.lip = asin(clampf(-road.sample(s).basis.z.y,-1.,1.))
		d.air.rotation = Quaternion(Vector3.BACK,angle)
		d._touchdown(road,s)
		expect(d.speed<last_speed and d.air.contact_rate<last_rate,"progressive landing penalty "+str(angle))
		expect(d.missed_time==0. and d.reentry==0.,"right the body on the road")
		if angle<.1: expect(d.air.safe and d.air.crash_load==0. and d.speed>78.,"clean landing unchanged")
		if angle>3.:
			expect(d.speed>25. and d.speed<28. and d.air.contact_rate>4. and d.air.contact_rate<5.,"roof landing severity")
			expect(d.reset_cooldown>=.6,"no instant reset on the roof")
		last_speed = d.speed
		last_rate = d.air.contact_rate
	var duration := Driver.FALL_TIME
	var restart := 19.
	for margin in [.33,2.,5.,10.]:
		var d := Driver.new(c,0,1,true,true)
		d.road_id = road.id
		d.previous_road = road.id
		d.distance = road.at(s)
		d.lane = road.side_width(s,1.)+margin
		d.speed = 80.
		d.air_rate = 65.
		d.air_time = 1.8
		d.air.lip = asin(clampf(-road.sample(s,d.lane).basis.z.y,-1.,1.))
		d._touchdown(road,s)
		expect(d.missed_time>duration and d.missed_time<=Driver.FALL_TIME+.241,"bounded extra time outside")
		duration = d.missed_time
		d._recover_fall(duration)
		expect(d.speed<restart and d.speed>=15. and d.recovery_alpha()==1.,"less initial speed on a wider miss")
		restart = d.speed


func _init() -> void:
	Profile.testing = true
	Profile.loaded = true
	Profile.difficulty = 2
	Profile.laps = 3
	var base := Course.new()
	landing_load(base)
	for hz in [60,120,240]:
		for style in ["idle","steer","flick","counter","two","bank","crash","both","late","pitch","mixed","miss"]:
			flight(base,style,hz)
	var slow := takeoff(base,base.roads[0],0,true,1./120.,44.)
	var fast := takeoff(base,base.roads[0],0,true,1./120.,91.)
	expect(fast.air.lift>slow.air.lift+1. and fast.air_rate>slow.air_rate and fast.jump.margin>slow.jump.margin and fast.air_pace>slow.air_pace,"Approach affects trajectory")
	for n in 15:
		var c := Course.new(n)
		for ramp in c.roads:
			if ramp.action=="ramp": field(c,ramp)
	print("Flight test 60 / 120 / 240 Hz, maximum attitude step ",snappedf(rad_to_deg(largest_motion),.01)," deg")
	print("NPCs ",npc_count," safe ",npc_safe," no trick ",npc_idle," max lift difference to player ",npc_peak)
	expect(npc_count==348 and npc_safe>npc_count*.944 and npc_idle>22 and npc_idle<91,"Opponent control on 58 ramps")
	print("Free flight ",checks," checks, ",bad," failures")
	quit(1 if bad else 0)
