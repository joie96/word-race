extends RefCounted
## Human-input regression pilot. Sends only game controls, at 15 Hz. Never
## teleports, edits a driver's state, changes race time or overrides opponents.
const Driver = preload("res://race/driver.gd")
const Props = preload("res://race/objects.gd")
const Profile = preload("res://core/profile.gd")


# Test drivers estimate their own boost timing from the remaining
# runway. The game has no timing prompt or automatic boost.
static func launch_window(d: Driver,gap: float) -> bool:
	if not d.can_boost() or d.pad_time>0.: return false
	var pace := d.speed*Driver.Dynamics.ROAD_RATE
	var forward := sqrt(maxf(0.,pace*pace-d.lateral_speed*d.lateral_speed))
	var burn := minf(1.11/d.thrust_rate(),d.nitro/d.jet_cost())
	var extra := minf(maxf(0.,d.jet_limit()-d.speed),d.jet_force()*burn)
	var range_m := forward*(.205+burn)+.5*extra*Driver.Dynamics.ROAD_RATE*burn
	return gap<=maxf(8.,range_m)


static func perform(d: Driver) -> void:
	# Follow the displayed directions using only the two analogue axes.
	# At 15 Hz use the predicted resting angle and allow for the next
	# control sample. Releasing a stick is not a request to snap upright.
	var controls := d.input
	controls.drift = false
	controls.camera_tap = false
	controls.recover_tap = false
	controls.brake = 0.
	controls.boost = false
	controls.roll = 0.
	controls.flip = 0.
	controls.gas = float(d.flight>.94)
	var t := d.flight*d.air_time
	if t<.041 or d.sequence.active<0: return
	var target := Vector2.ZERO
	for n in d.sequence.count():
		var axis := d.air.vector_for(d.sequence.pattern[n])
		target += axis*TAU
		var amount := (target-d.air.predicted()).dot(axis)
		if amount<.034: continue
		var rate := (axis*Vector2(d.air.ROLL_RATE,d.air.PITCH_RATE)).length()
		var value := axis*minf(1.,amount*15./rate)
		controls.roll = value.x
		controls.flip = -value.y
		break


# Keep the measured pace and launch settings of the input pilot.
# They are independent of any unlock reward attached to the route.
static func race_pace(d:Driver) -> bool:
	return Profile.mode==Profile.QUICK and Profile.difficulty>0 and d.course.id in [1,2,3,5,6,9,10,11,13,14]


# Look for a bend which would saturate steering lock at our entry speed.
# Brake before its entrance. Use the same tyre model as the other cars.
static func bend_limit(d: Driver,s: float,lane: float,pace := 150.) -> float:
	var racing: bool = race_pace(d)
	# Leave some grip for the second half of a chicane and for
	# unwinding the rear axle on cars set up for long drifts.
	var load := 1.10 if racing else .87
	if racing and d.course.id==11: load = 1.08
	return minf(pace,d.corner_speed(d.road(),s,lane,load,.084))


static func brake_for_bend(d: Driver,s: float,lane: float,pace := 150.) -> void:
	if d.input.brake>0.: return
	var limit := bend_limit(d,s,lane,pace)
	if d.speed<limit: return
	d.input.gas = 0.
	d.input.brake = clampf((d.speed-limit)*.37,0.,1.)
	d.input.boost = false


static func command(d: Driver, props: Props, goal: int,prefer_ramps := false) -> void:
	# Wall challenge chains three fire wheels across two laps.
	if goal==14 or (goal==8 and d.wall_time<1.): prefer_ramps=true
	var road := d.road()
	var progress := fposmod(d.distance,d.course.length_m)
	var s := road.local_m(progress)
	if d.steer_from_field(road): return
	var controls := d.input
	var target := 0.
	var chase := goal in [0,2,6,7,14] or (goal==13 and d.rings<40)
	var curb := false
	controls.gas = 1.
	controls.brake = 0.
	controls.drift = false
	controls.camera_tap = false
	controls.recover_tap = false
	controls.flip = 0
	controls.roll = 0
	# Save a jump charge when aiming for rings. Several strings are on
	# the upper trajectory, including the double jump after the ice shaft.
	var keep := chase or goal in [5,8,9,12,14]
	if race_pace(d) and d.race_time==0.:
		# Timed launch. Sample the visible countdown at the same 15 Hz as steering.
		controls.gas = float(d.grid_clock>3.-Driver.START_WINDOW+.07)
	controls.boost = d.can_boost() and (not keep or d.on_approach or d.course.jumps.is_empty())
	# A full tank wastes the next trick bonus. Spend the surplus on
	# exits and leave a reserve for the next launch.
	var use_surplus := goal in [6,7,9,12,14] or (goal==11 and prefer_ramps)
	if use_surplus and d.nitro>42. and d.pad_time<=0.:
		controls.boost = true
	if d.flight>=0. or road.height:
		controls.steer = 0.
		perform(d)
		return
	if chase:
		var j := props.locations.bsearch(Vector2(progress-1.6,-40.))
		while j<props.locations.size():
			var p := props.locations[j]
			if p.x-progress>86.: break
			if not d.collected[j] and props.branches[j]==road.id and absf(p.y)<8.6:
				target = p.y
				curb = true
				break
			j+=1
	if not curb:
		for pad in road.pads:
			if pad.x>s-3. and pad.x<s+70. and absf(pad.y)<9:
				target = pad.y
				break
	if goal==8 and d.wall_time<1.:
		if road.wall and road.length-s>62. and (not road.gate or not road.gate.closed(d.race_time)):
			target = road.wall*(21. if absf(road.lift(s))>.1 else 8.)
		for wheel in road.wheels:
			if s<wheel.station and wheel.station-s<122.:
				target = wheel.lane
				brake_for_bend(d,s,target,61.)
	# A short turn-out can pass completely between two controller samples.
	var choice := road
	var ahead := road.length-s
	if prefer_ramps and road.exits.size()==1 and ahead<89.:
		choice = d.course.roads[road.exits[0]]
		ahead += choice.length
	if choice.action=="fork" and ahead<(89. if prefer_ramps else 74.):
		var option := choice.preferred
		if chase: option = (choice.preferred+d.lap-1)%choice.exits.size()
		# Keep taking the jump lines for the extra NitroX on clean landings.
		if prefer_ramps or goal in [5,12]:
			for j in choice.exits.size():
				var branch := d.course.roads[choice.exits[j]]
				if branch.action=="ramp" and (not branch.gate or not branch.gate.closed(d.race_time)):
					option = j
		# Pick the open road on approach instead of relying on the old
		# side shield to push the test car out of a closed lane.
		option = choice.exits.find(d.course.permitted(choice,choice.exits[option],d.race_time))
		target = (float(option)/(choice.exits.size()-1)*2.-1.)*4.8
		# Aim for the narrower centre branch with enough spare steering
		# lock to stay on its side of the three-way crossover.
		if choice.exits.size()>2 and absf(target)<1.:
			var sweep := Driver.Dynamics.transport(choice.frames[0].basis,choice.frames[-1].basis)
			target = clampf(-2.*sweep,-1.47,1.47)
			# On a curved approach leave room to arrest sideways motion
			# before the shared deck ends and the centre ramp separates.
			brake_for_bend(d,s,target,minf(56.,58.-absf(sweep)*10.))
	if road.action=="ramp" and road.length-s<89.:
		target = 0.
		if goal==8:
			# Some exits consist of only one car length of road after the
			# jump. Land on the side leading to the next unlocked ramp.
			var arc := d.course.roads[road.exits[0]]
			var receiver := d.course.roads[arc.exits[0]]
			if receiver.action=="fork" and receiver.length<12.:
				for j in receiver.exits.size():
					if d.course.roads[receiver.exits[j]].action=="ramp":
						target=(-1. if j==0 else 1.)*1.72
			var width := road.length-s
			if width<37.: target -= clampf(d.lateral_speed*.11,-1.7,1.7)
			if width>39. and (absf(d.lane)>3. or absf(d.lateral_speed)>8.):
				brake_for_bend(d,s,target,61.)
		if road.length-s<(38. if goal==8 else 49.): controls.boost = true
		if goal==12 and d.jumped==1:
			# Deliberately drive a lower route without coming to a standstill
			# on a long approach, even if a rival slows us down.
			controls.brake = float(d.speed>56.)
			controls.gas = 1.-controls.brake
			controls.boost = false
	if goal==8 and d.wall_time<1. and road.action=="ramp" and road.common.y>s+5. and s<32.:
		# Carry the left line over the common deck after the high landing.
		# Aiming for the centre too early crosses back to the outside lane.
		target = -5.2
		if d.air.contact_age<.43: controls.brake = .76
	if goal==11 and d.drift_seconds<3.2 and d.speed>52 and not road.wall and road.length-s>78 and absf(d.course.curvature(road,s,60.))<.32 and absf(d.lane)<6.:
		# Tap at turn-in, then sustain with the accelerator and steering.
		controls.drift = not d.drift
		target = sin(s*.038)*2.4
		controls.boost = false
	# Hold an outside line to the first fork.
	if goal==14 and d.distance<.05:
		target = -5.84
	# Keep right of the closed ramp at the crowded Polar Towers start. Leave
	# room for the pack before chasing a ring on the inside of the fork.
	if goal==13 and d.lap==1 and road.id==1 and s<road.common.x:
		target = 4.1
	if goal==8 and d.wall_time>=1.:
		controls.boost = d.can_boost() and d.pad_time<.015
	if not controls.drift and not (road.action=="ramp" and road.length-s<49.):
		brake_for_bend(d,s,target)
	# Spend the remaining fuel on the last lap, saving a launch burst
	# only when a ramp is still needed for the trick objective.
	if (goal==14 or (goal==11 and prefer_ramps)) and d.lap==3 and (d.tricks>=10 or road.action!="ramp"):
		controls.boost = d.can_boost() and d.pad_time<=0. and controls.brake<=.24
	controls.steer = d.aim_at(road,s,target,.009 if goal==11 else .053)
	if goal==8 and d.air.contact_age<.52 and d.wall_time<1. and road.common.x>s+5. and s<36.:
		var neighbour := d.course.roads[road.nearby.x]
		if neighbour.action=="ramp" and neighbour.gate and not neighbour.gate.closed(d.race_time):
			controls.steer = -1.
			controls.brake = .54
			controls.boost = false


# Film the same driving inputs in a short inspection or in the full tour.
# Follow the prompt unless the shot calls for a specific landing.
static func replay(d: Driver,props: Props,flags: PackedStringArray) -> void:
	command(d,props,d.course.id,flags.has("ramps"))
	var wide := flags.has("miss") or flags.has("grazing")
	if wide and d.on_approach and d.flight<0.:
		var ramp := d.road()
		var run_up := 63. if flags.has("miss") else 29.
		if ramp.length-ramp.local_m(fposmod(d.distance,d.course.length_m))<run_up: d.input.steer = 1.
	if flags.has("single") and d.flight>=0.:
		d.input.flip = 0
		d.input.roll = -float(d.flight*d.air_time>.104 and d.flight*d.air_time<.882)
		d.input.gas = float(d.flight>.556)
	if d.flight>=0.:
		var t := d.flight*d.air_time
		# Only control inputs. Inspect a soft landing, an incomplete second
		# rotation and a missed jump under the same camera and light.
		if flags.has("bank") or flags.has("crash") or wide:
			d.input.flip = 0.
			d.input.roll = float(t>.06 and t<(1.071 if flags.has("crash") else .738))
			d.input.steer = 0.
	if flags.has("short"): d.input.boost = false
	if flags.has("long"): d.input.boost = d.on_approach
