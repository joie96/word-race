extends RefCounted
## Arcade simulation in the road's moving coordinate frame. Distances never
## wrap: race order, lap timing and checkpoints use the same scalar progress.
const Lang = preload("res://i18n/language.gd")
const Dynamics = preload("res://race/dynamics.gd")
const Jump = preload("res://race/jump.gd")
const Crest = preload("res://race/crest.gd")
const FreeFlight = preload("res://race/freeflight.gd")
const Course = preload("res://race/course.gd")
const Hull = preload("res://race/hull.gd")
const Guard = preload("res://race/guardrail.gd")
const Vehicle = preload("res://race/vehicle.gd")
const Controls = preload("res://race/controls.gd")
const Profile = preload("res://core/profile.gd")
signal cue(kind: String)

const RING_NX := 2.375
const PAD_NX := 0. # Strips provide thrust only.
const NITROX_COST := 37.5

var course: Course
var rig: Vehicle
var hull: Vector3
var bound: float
var yaw: float:
	get: return heading+drift_angle+impact_yaw
var steering_help := 0
var support := preload("res://race/assistance.gd").new()
var wheelbase := 2.6
var drift_angle := 0.
var turn_kick := 0.
var tire_slip := 0.
var cold_axles := Vector2.ZERO
var ice_slip := 0.
var drift_catch := 0. # Entry window for the separate handbrake.
var drift_side := 0.
var scrape := 0.
var last_rail := 0.
var input := Controls.new()
var slot: int
var human: bool
var model: int
var vmax: float
var thrust: float
var grip_factor: float
var chassis: int
var setup: Vector4
var front_steer := 0.
var slide := 0.
var wheelspin := 0.
var inertia: float
var brake_load := 0.
var brake_force: float
var tank_capacity: float
var charge_rate: float
var boost_factor: float
var corner_loss: float
var label: String
var distance := 0.0
var lane := 0.0
var heading := 0.0
var traversal := preload("res://race/traversal.gd").new()
var wrong_way: bool:
	get: return traversal.wrong_way
var speed := 0.0
var steer := 0.0
var drift := false
var boosting := false
var nitro := 28.
var meter := 0.
var burst_length := .85
var regeneration := 0.
var recovered := 0.
var boost_used := 0.
var boost_ratio := 0.
var boost_cue := 0.
var jump := Jump.new()
var crest := Crest.new()
var fall_clearance := 0.
var fall_rotation := Basis.IDENTITY
var message_ready := 0.
var pad_time := 0.0
var last_pad := -1
var collision := 0.0
var contact_this_step := false
var impact_strength := 0.
var impact_speed := 0.
var contact_point := Vector2.ZERO
var knocked := 0
var impact_time := 0.
var car_contacts := 0
var rail_contacts := 0
var contact_slot := -1
var side_kick := 0.0
var flight := -1.0
var stunt := 0
var last_stunt := 0
var tricks := 0
var air := FreeFlight.new()
var approach_speed := 0.
const FALL_TIME := .73
const REENTRY_TIME := .36
var missed_time := 0.
var fall_duration := FALL_TIME
var rescue_speed := 19.
var field_contact: Course.Relay
var fall_lead := 0.
var reentry := 0.
var tumble := Vector3.ZERO
var fall_velocity := Vector3.ZERO
var missed_jumps := 0
var failed_landings := 0
var landed := 0.0
var combo := 0
var sequence := preload("res://race/combo.gd").new()
var road_id := 0
var previous_road := -1
const CROSS_TIME := .22
var cross_hold := 0.
var surface_change := Quaternion.IDENTITY
var station_offset := 0.
var ranked_distance: float:
	get: return distance+station_offset
var lateral_speed := 0.
var impact_slip := 0.
var impact_spin := 0.
var impact_turn := 0.
var impact_yaw := 0.
var steering_rate := 0.
var air_rate := 0.
var air_gravity := Vector2(1.83,1.85)
var air_pace := 0.
var launch_pace := 0.
var air_time := 0.
var stunt_pulse := 0.
var reverse_speed := 0.
var reverse_hold := 0.
const START_WINDOW := .5
var grid_load := 0.
var grid_throttle := false
var grid_timing := -1.
var grid_clock := 0.
var grid_target := 0.
var launch_time := 0.
var perfect_start := false
var preview_ramp := -1
var launch_long := true
var ramp_latched := false
var launch_reserve := 0.
var lip_speed := 0.
var on_approach := false
var wall_time := 0.
var boost_seconds := 0.
var drift_seconds := 0.
var clean_drift := 0.
var slide_time := 0.
var boost_jump := false
var powered := false
var mixed_combo := false
var trick_mask := 0
var combos := 0
var perfect_jumps := 0
var combo_chain := 0
var safe_ranges := 0
var jumped := 0
var ranges := 0
var best_combo := 0
var pad_count := 0
var air_count := 0
var landing_force := 0.
var landing_yaw := 0.
var touchdown_corner := Vector2.ZERO
var body_pitch := 0.
var body_roll := 0.
var heave := 0.
var pitch_velocity := 0.
var roll_velocity := 0.
var heave_velocity := 0.
var mass := 1.
var previous_distance := 0.
var wall_ride := false
var rings := 0
var ring_pulse := 0.
var race_time := 0.
var wheels := 0
var shortcuts := 0
var last_wheel: Course.Relay
var wall_permit := false
var wall_access := false
var wall_counted := false
var surge := 0.
var cells: int:
	get: return sequence.cells()
var surges := 0
var collected := PackedByteArray()
var lap := 1
var lap_times := PackedFloat64Array()
var last_lap := 0.0
var best_lap := 0.0
var lap_start := 0.0
var finish := 0.0
var rollout := 0.0
var rank := 1
var message := ""
var message_time := 0.0
var ai_lane := 0.0
var ai_delay := 0.0
var ai_target := 0.0
var ai_brake_limit := 150.
var ai_think := 0.0
var ai_boost := false
var bend := 0.0
var travel := 0.0
var reset_cooldown := 0.0


func _init(path: Course, index: int, vehicle: int, local: bool, solo: bool) -> void:
	course = path
	slot = index
	model = vehicle
	hull = Vehicle.dimensions(vehicle)
	bound = Vector2(hull.x,maxf(hull.z,hull.y)).length()
	var rating: Dictionary = Vehicle.RATINGS[vehicle]
	mass = Dynamics.MASS[Vehicle.WEIGHT[model]-1]
	vmax = Dynamics.top_speed(rating.speed)
	brake_force = Dynamics.brake_force(rating.braking,mass)
	thrust = Dynamics.TORQUE[rating.acceleration-1]
	grip_factor = Dynamics.grip(rating.handling)
	chassis = Vehicle.CHASSIS[model]
	setup = Dynamics.HANDLING[chassis]
	crest.rebound = setup.z
	corner_loss = (Vehicle.MAX_STAT-rating.handling)*1.95
	tank_capacity = Dynamics.capacity(rating.boost)
	charge_rate = Dynamics.charging(rating.boost)
	boost_factor = Dynamics.jet_factor(rating.boost)
	burst_length = [.51,.55,.59,.63,.67,.71][rating.boost-1]
	if Profile.mode==Profile.SCHOOL and Profile.lesson==1: nitro = tank_capacity
	meter = nitro
	human = local
	steering_help = Profile.steering[slot] if human else 0
	wheelbase = Vehicle.FRONT_AXLE[model]+Vehicle.REAR_AXLE[model]
	label = (Lang.text("PLAYER %d") % (index+1)) if human else str(Vehicle.PILOTS[vehicle]).get_slice(" ",0).to_upper()
	rank = 1 if solo else 6-index
	inertia = Dynamics.steering_inertia(mass,wheelbase,grip_factor)
	if chassis==Vehicle.Chassis.LIGHT: inertia*=.93
	start_position(solo)
	collected.resize(100)
	ai_delay = .12+.065*((slot*3+1)%5)
	ai_lane = lane


# The grid holds the chassis while the driven wheels can spin. Both
# humans and AI must commit in the final half beat before the green light.
func grid_step(dt: float, remaining: float) -> void:
	grid_clock += dt
	if not human:
		if grid_target==0.:
			var rng := RandomNumberGenerator.new()
			# Replays in the test suite use a reproducible grid. Live
			# races draw fresh reaction times, even on a restart.
			if Profile.testing: rng.seed = hash(Vector4i(course.track_id,slot,model,Profile.difficulty+Profile.laps*3))
			else: rng.randomize()
			var success: bool = rng.randf() < [.10,.43,.81][Profile.difficulty]
			grid_target = rng.randf_range(.25,START_WINDOW-.02) if success else rng.randf_range(.62,1.78)
		var engine := .32+.20*sin(grid_clock*(6.4+.53*slot)+slot*1.3)
		input.gas = 1. if remaining<=grid_target else engine
	grid_load = move_toward(grid_load,input.gas,dt*(3.25 if grid_load<input.gas else 5.3))
	# Hysteresis keeps a noisy trigger from generating a second press.
	# Releasing a brake on an already held throttle is not a new press.
	var pressed := input.gas>=(.61 if grid_throttle else .68)
	if pressed and not grid_throttle: grid_timing = remaining
	grid_throttle = pressed
	if not pressed or input.brake>=.15 or input.drift: grid_timing = -1.
	wheelspin = smoothstep(.34,1.,grid_load)*(7.8+1.6*sin(grid_clock*37.+slot))
	body_pitch = grid_load*(.016+.004*sin(grid_clock*61.+model))
	body_roll = grid_load*.004*sin(grid_clock*49.+slot)
	if rig: draw_vehicle(dt)


func release_grid() -> void:
	perfect_start = grid_throttle and grid_timing>0. and grid_timing<=START_WINDOW+.000001
	launch_time = .83 if perfect_start else 0.
	if perfect_start:
		ai_delay = 0.
		if human: cue.emit("boost")
	elif not human:
		input.gas = 0.
		ai_delay *= [1.,.68,.37][Profile.difficulty]
	grid_load = 0.
	grid_throttle = false
	grid_timing = -1.


func start_position(solo: bool) -> void:
	# Six staggered boxes, alternating lanes at 12.25 m intervals.
	distance = 0. if solo else -(8.+(5-slot)*12.25)*course.roads[course.last].rate
	lane = 0. if solo else (4.08 if slot%2==0 else -4.08)
	road_id = course.first if solo else course.last
	traversal.reset()
	traversal.incoming.clear()


func notify(text: String, time := 1.15) -> void:
	message = text
	message_time = time


# Charge earned in normal driving scales with the car's boost rating.
# Stunt rewards are fixed NX amounts and use the same physical capacity.
func charge_nx(units: float) -> float:
	var before := nitro
	nitro = minf(tank_capacity,nitro+units*charge_rate)
	return nitro-before


static func nx_award(amount: float,full: bool) -> String:
	if full and amount<=0.: return Lang.text("TANK FULL")
	var credit := "+<1 NX" if amount>0. and amount<.5 else "+%d NX"%roundi(amount)
	return credit+Lang.text("  •  FULL") if full else credit


func collect(index: int) -> void:
	if collected[index]: return
	collected[index] = 1
	rings += 1
	ring_pulse = .205
	charge_nx(RING_NX*(2. if surge>0. else 1.))
	if rings in [25,35,50,75,100]: notify(Lang.text("%d / 100 RINGS")%rings)
	cue.emit("ring")


func _activate(edge: Course.Road,s: float) -> void:
	for wheel in edge.wheels:
		if not wheel.available(race_time,slot): continue
		if flight>=0.:
			var center := edge.sample(wheel.station,wheel.lane)
			if edge.height:
				center.basis = Basis.looking_at((edge.frames[-1].origin-edge.frames[0].origin).normalized())
			var offset := center.affine_inverse()*(pose()*Vector3(0.,1.16,0.))
			if absf(offset.y-wheel.height())>3.64 or absf(offset.x)>3.34 or absf(offset.z)>2.7: continue
		elif absf(wheel.station-s)>2.7 or absf(lane-wheel.lane)>3.: continue
		wheel.take(race_time,slot)
		last_wheel = wheel
		wheels += 1
		var credit := charge_nx(13.)
		notify(Lang.text("FIRE WHEEL   ")+nx_award(credit,nitro>=tank_capacity) if wheel.free else Lang.text("GATE OPEN   %d s")%wheel.duration,1.3)
		cue.emit("wheel")


func hit(power: float, side: float,other := -1,point := Vector2.ZERO,closing := 0.) -> void:
	# A second contact can reverse the velocity during the sound and rumble
	# cooldown. The render step must still use the post-impact motion.
	contact_this_step = true
	var force := .26+.74*smoothstep(2.,21.,closing)
	if other>=0: force = .23+.77*smoothstep(1.25,18.5,closing)
	# Suppress repeated scraping. A new, much harder collision with
	# another driver may still be felt before the first pulse is over.
	if collision<=0. or (collision<.19 and other>=0 and other!=contact_slot and force>impact_strength+.18):
		contact_slot = other
		if other>=0: car_contacts += 1
		else: rail_contacts += 1
		impact_strength = force
		impact_speed = speed
		contact_point = point if other>=0 else Vector2(-side,clampf(yaw*side*6.,-.86,.86))
		if rig: rig.strike(contact_point,impact_strength,speed*Dynamics.ROAD_RATE,other<0)
		roll_velocity -= contact_point.x*(1.14 if other>=0 else .87)*impact_strength
		pitch_velocity += contact_point.y*(.76 if other>=0 else .57)*impact_strength
		collision = .26
		cue.emit("bump")
	speed *= 1.0-power


func road() -> Course.Road:
	return course.resolve(distance,road_id)


# Signed bumper spacing in physical metres. Only adjacent sections can
# share a contact across a seam. Parallel branches never collide by progress.
func spacing(other) -> float:
	var delta := wrapf(other.distance-distance,-course.length_m*.5,course.length_m*.5)
	var edge := course.roads[road_id]
	if road_id==other.road_id: return delta/edge.rate
	if absf(delta)>90.: return INF
	if delta>0. and edge.exits.has(other.road_id):
		var here := edge.local_m(fposmod(distance,course.length_m))
		var there := course.roads[other.road_id].local_m(fposmod(other.distance,course.length_m))
		return (edge.length-here)+there
	if delta<0. and edge.entries.has(other.road_id):
		var prev := course.roads[other.road_id]
		return -edge.local_m(fposmod(distance,course.length_m))-(prev.length-prev.local_m(fposmod(other.distance,course.length_m)))
	return INF


func _avoid(others: Array, low: float, high: float) -> void:
	# Leave room for an overtaking car even while aiming at a pad or fork.
	# Hold the passing side once wheels overlap to avoid weaving through traffic.
	var left := low
	var right := high
	var limit := INF
	var wanted := clampf(ai_lane,low,high)
	for other in others:
		if other==self or other.finish>0 or other.flight>=0.: continue
		var gap := spacing(other)
		var closing: float = speed-other.speed
		if gap< -7.-minf(8.,maxf(-closing,0.)*.6) or gap>minf(42.,14.+maxf(closing,0.)*.82): continue
		var offset: float = lane-other.lane
		var middle: float = other.lane+clampf(other.lateral_speed*.11,-.72,.72)
		var padding := 3.08+minf(.86,absf(closing)*.046)
		if gap< -4.8 and absf(offset)<1.9: continue
		if gap>8. and absf(wanted-middle)>padding and absf(offset)>3.6: continue
		var on_right := offset>0 if absf(offset)>.55 else (wanted>middle if absf(wanted-middle)>1. else middle<0.)
		if gap>5.5 or absf(offset)<1.5:
			if middle+padding>right: on_right = false
			elif middle-padding<left: on_right = true
		if on_right: left = maxf(left,middle+padding)
		else: right = minf(right,middle-padding)
		if gap>=4. and absf(offset)<2.06 and closing>1. and gap<6.+closing*.22:
			limit = minf(limit,other.speed-1.+.38*(gap-4.))
	if left<=right:
		ai_lane = clampf(wanted,left,right)
	else:
		ai_lane = clampf(lerpf(lane,(left+right)*.5,.4),low,high)
	if limit<ai_target:
		ai_target = maxf(0.,limit)
		ai_brake_limit = ai_target
		ai_boost = false


# Once the nose rebounds, steer along the wall towards the side where
# the divider starts. This also covers a common ramp after two feeders,
# which does not have a single preferred neighbouring route.
func steer_from_field(edge: Course.Road) -> bool:
	if not field_contact or edge.entrance!=field_contact or not field_contact.closed(race_time): return false
	var side := 1. if edge.rails[0].y<.5 else -1.
	input.boost = false
	input.drift = false
	input.gas = 1.
	input.brake = 0.
	input.steer = side*.75
	ai_think = 0.
	return true


# Score physical distance saved on this link, not its raw length:
# two exits need not lead to the same merge. Do not commit to a gate
# that will close before the car can reach the plate.
func _race_line(edge: Course.Road,s: float,time: float,preferred: int) -> int:
	var best := -INF
	var choice := preferred
	for i in edge.exits.size():
		var branch := course.roads[edge.exits[i]]
		if branch.gate and not branch.wall and not branch.gate.free:
			var front := course.field_road(branch)
			var reach := edge.length-s+maxf(0.,front.field_m)
			if branch.gate.expiry<=time+reach/maxf(22.,speed*Dynamics.ROAD_RATE)+.19: continue
		var score := minf(2.,branch.pads.size())*9.
		if nitro<tank_capacity*.7: score += minf(8.,branch.ring_line.size())*1.14
		if edge.to_ramp_fork==0.:
			# The launch lane alone is a poor estimate of the route.
			# Weigh the whole shortcut against a late change of lanes,
			# a short landing and the available pads on the through road.
			if branch.id==edge.ramp_lane:
				var ready := smoothstep(.38,1.,nitro*thrust_rate()/jet_cost())
				var across := maxf(0.,lane*(1. if i==0 else -1.))
				score=clampf(edge.ramp_saving*.54,9.,82.)-9.+ready*22.-across*4.8
		else:
			score+=(branch.rate-1.)*minf(440.,branch.length)
			if branch.action=="ramp": score+=21.
		if i==preferred: score += 12.+1.8*slot
		if score>best:
			best = score
			choice = i
	return choice


# The pylons and breakaway barriers line the outside of a slalom.
# Clear the nearest row first. Cars behind see the gap after an impact.
func _slalom(edge: Course.Road,s: float) -> void:
	var horizon := clampf(speed*Dynamics.ROAD_RATE*.91,24.,66.)
	for i in edge.markers.size():
		var marker := edge.markers[i]
		var ahead := marker.x-s
		if ahead>horizon: break
		if ahead< -1. or course.cleared_markers[edge.first_marker+i]: continue
		if marker.z<=.5 and (edge.action=="ramp" or edge.action=="fork"): continue
		var clearance := hull.x+(3.48 if marker.z>.5 else 1.17)
		horizon = minf(horizon,ahead+11.)
		# A wall lane or the clear side of a centre barrier can already
		# be outside the whole row. Don't steer back across the obstacle.
		if absf(marker.y-ai_lane)>=clearance: continue
		var pass_left := marker.y>0. if absf(marker.y)>1.65 else ai_lane<marker.y
		ai_lane = marker.y+(-clearance if pass_left else clearance)


func think(dt: float, time: float, others: Array) -> void:
	var level := Profile.difficulty
	if time < ai_delay: return
	var edge := road()
	var s := edge.local_m(fposmod(distance,course.length_m))
	if steer_from_field(edge): return
	if flight>=0. or edge.height:
		# Stunts and fuel are separate. A rival can extend the jump with
		# real thrust, but cannot steer towards a painted landing lane.
		input.steer = 0.
		var action := air.pilot(air_time*flight)
		input.roll = action.x
		input.flip = -action.y
		input.boost = ai_boost and can_boost() and jump.thrust<1.17 and flight<.65
		input.brake = 0.
		input.drift = false
		return
	input.roll = 0
	input.flip = 0
	ai_think -= dt
	if ai_think <= 0.0:
		ai_think = (.071+.011*slot)*[1.,.79,.52][level]
		ai_brake_limit = 150.
		var left := course.curvature(edge,s,45.)
		var curvature := absf(left)
		var aggression := float((slot*7+3)%6)/5.0
		# This is a pedal request. All drivers use the same engine, tyres,
		# charge consumption and speed limits in _drive and advance_flight.
		ai_target = vmax
		if level<2:
			var pace := (65. if level==0 else 76.5)+(aggression-.5)*4.1+sin(time*.66+slot)*1.05
			ai_target = minf(vmax,pace-minf(16.,curvature*(11. if level==0 else 5.)))
		ai_lane = clampf(-left*4.4,-3.6,3.6) + sin(time*.64+slot*7.0)*1.65
		ai_lane += (float(slot%3)-1)*1.55
		if level==2:
			# Use more of the inside lane, with less mid-corner weaving.
			ai_lane = clampf(-left*7.4,-4.1,4.1)+sin(time*.53+slot)*.43
			# Harvest reachable strings on shallow bends. Real pads,
			# traffic and the take-off line have priority over pickups.
			if curvature<.59 and nitro<tank_capacity-8. and not on_approach and not edge.wall:
				for ring in edge.ring_line:
					var gap := ring.x-s
					if gap< -1. or gap>84. or collected[int(ring.z)]: continue
					if absf(ring.y)>7.1 or absf(lane-ring.y)>maxf(2.2,gap*.165): continue
					ai_lane = move_toward(ring.y,ai_lane,.82)
					break
		for pad in edge.pads:
			if pad.x>s-3. and pad.x<s+(101. if level==2 else 70.) and (level==2 or (slot+lap)%3!=0):
				if absf(pad.y)<11. or ((slot+lap)%2==0 and edge.lift(s)!=0):
					if level==2 and absf(pad.y-lane)>maxf(2.7,(pad.x-s)*.215): continue
					ai_lane = pad.y
					if level==2: break
		var reserve := 29. if level==1 else (3. if speed<vmax-2. else 10.)
		var continuing := ai_boost
		# Save the energy needed for the higher landing. Pay for it as
		# close to the take-off as possible so launch_reserve won't decay.
		if level==2 and edge.action=="ramp" and edge.length-s<385.:
			reserve = maxf(reserve,jet_cost()/thrust_rate()+2.)
			continuing = false
		if level==2 and edge.to_ramp_fork<INF:
			var ahead := edge.length-s+edge.to_ramp_fork
			# Some drivers spend the charge exiting the bend, others keep
			# a burst for a long jump. Actual fuel and tyre limits still apply.
			var focus := .34+.48*aggression+.17*float((slot+lap)%2)
			var reach := 150.+focus*380.
			if ahead<reach and (lap<Profile.laps or course.length_m-fposmod(distance,course.length_m)>ahead):
				var share := smoothstep(.49,.90,focus)
				reserve=maxf(reserve,share*(jet_cost()/thrust_rate()+2.))
				if share>.1: continuing=false
		if lap==Profile.laps and course.length_m-fposmod(distance,course.length_m)<290.: reserve=0.
		ai_boost = level>0 and curvature<(.75 if level==2 else .41) and pad_time<=0. \
			and nitro>(1. if continuing else reserve) and speed<jet_limit()-(3. if level==2 else .86)
		if level==2:
			# Spend the first burst where engine pull starts to fade. After
			# a corner, use even a partial refill to regain cruising speed.
			if speed<25. and time<2.: ai_boost = false
			if speed>vmax+5. and nitro<20. and reserve>0.: ai_boost = false
		if ai_boost: ai_target = minf(jet_limit(),ai_target+16.)
		if edge.action=="fork" and edge.length-s<76:
			var option := (slot+2*lap+edge.id)%edge.exits.size()
			if level==2:
				if edge.to_ramp_fork==0.: option=(slot+lap+course.track_id)%2
				option = _race_line(edge,s,time,option)
			option = edge.exits.find(course.permitted(edge,edge.exits[option],time))
			ai_lane = (float(option)/(edge.exits.size()-1)*2.-1.)*(3.74 if level==2 else 4.42)
		if edge.action=="ramp" and edge.length-s<65:
			var route := (slot+lap+edge.id)%4
			ai_lane = [-4.7,3.8,-2.8,5.1][route]
			if level>0 and (slot+lap)%3<=level: ai_lane *= .47
			ai_boost = can_boost() and (route!=0 or level>0) and (level!=2 or edge.length-s<43. or speed<68.)
			ai_target = jet_limit() if ai_boost else vmax
			if level<2: ai_target = minf(85.,ai_target)
		var relay_turn := false
		for wheel in edge.wheels:
			if time<wheel.expiry or wheel.station<=s or (slot+lap)%3>level: continue
			if level==2 and edge.action=="ramp" and not course.tour.is_empty() and wheel.station-s<118.:
				# A pickup in the run-up can follow a tight counter-bend.
				# Settle the slip before starting the jet, not at the lip.
				relay_turn = true
				ai_lane = wheel.lane-clampf(lateral_speed*.18,-2.36,2.36)
				ai_boost = false
			elif wheel.station-s<(147. if edge.wall else 72.): ai_lane = wheel.lane
		if level==2 and not edge.markers.is_empty() and absf(ai_lane)<11.: _slalom(edge,s)
		var left_space := edge.side_width(s,-1.)-2.15
		var right_space := edge.side_width(s,1.)-2.15
		if not edge.trim.is_empty():
			left_space = minf(left_space,edge.side_width(s+9.,-1.)-2.15)
			right_space = minf(right_space,edge.side_width(s+9.,1.)-2.15)
		var bank_open := edge.wall!=0 and (not edge.gate or not edge.gate.closed(time) or wall_permit)
		var room := edge.lift(s)*23. if bank_open else 0.
		_avoid(others,-left_space+minf(0.,room),right_space+maxf(0.,room))
		# A last-second lane change launches the car sideways. A short
		# connector between jumps may offer only half a second on tyres.
		# Commit to the current side and use the stick to bleed slip
		# before the lip. The flight itself gets no course correction.
		if edge.action=="ramp" and edge.length-s<78.:
			var budget := maxf(0.,edge.length-s-11.)*.042
			var track := clampf(lane,-5.7,5.7)
			ai_lane = clampf(ai_lane,track-budget,track+budget)
			ai_lane -= clampf(lateral_speed*.096,-1.68,1.68)
		# Plan a braking distance before committing throttle or fuel.
		# Quicker opponents accept higher cornering loads and can slide.
		if not on_approach or relay_turn:
			var load: float = [.73,.99,1.38][level]
			if level==2:
				load += .078*aggression+.084*smoothstep(.22,.91,slide)
				# A car pushed wide needs a little extra turn-in distance.
				load -= .14*smoothstep(3.,7.,lane*signf(left))
				# A tight road has less space to catch the slide. Prepare
				# before the pinch, including the exit from an upper deck.
				if not relay_turn and not edge.wall and load>1.:
					load*=lerpf(.68,1.,smoothstep(6.6,10.3,edge.width(s+55.)))
			var budget := corner_speed(edge,s,ai_lane,.86 if relay_turn else load,.12-.027*level,7 if level==2 else 9)
			ai_brake_limit = minf(ai_brake_limit,budget)
			ai_target = minf(ai_target,budget)
			if speed+(5. if level==2 else 3.)>budget: ai_boost=false
	var anticipatory := course.curvature(edge,s,14. if level==2 else 10.0)
	var aim := ai_lane
	if level==2 and not edge.wall and not on_approach:
		# Successive pad, traffic and bend targets can switch sides in a
		# single tick. Steer against the lateral momentum already committed.
		# At the divide the actual exit, instead of a midpoint, matters.
		var approach := smoothstep(13.,52.,edge.length-s) if edge.action=="fork" else 1.
		var settle := smoothstep(43.,80.,speed)*approach
		var span := 3.45+1.65*(1.-settle)
		var offset := clampf(lateral_speed*.105*sqrt(inertia),-3.4,3.4)
		aim=lerpf(ai_lane,lane+clampf(ai_lane-lane,-span,span)-offset,settle)
	input.steer = aim_at(edge,s,aim)
	input.gas = clampf((ai_target-speed)*.33+.21,0,1)
	# Never brake away a pad or landing boost just to meet a cruise target.
	var brake_at := ai_brake_limit if level>0 else ai_target
	input.brake = 0. if on_approach and ai_boost else clampf((speed-brake_at-1.6)*.165,0,1)
	if level==2 and speed<ai_brake_limit+1.: input.gas=1.
	input.drift = absf(anticipatory)>(.166 if level==2 else .137) and absf(input.steer)>.56 and speed>44. and level>0 and not edge.wall
	input.boost = ai_boost and input.brake<.08


# Maximum approach speed from lateral force v²/r, including the distance
# still available to slow down. Only opponents and regression drivers
# request this speed estimate. Player assistance cannot touch the pedals.
func corner_speed(edge: Course.Road,s: float,target: float,load := .88,reaction := .09,steps := 9) -> float:
	if edge.height or edge.on_ramp(s)>.001: return 150.
	# A wall can end directly in a hairpin. A driver staying on the
	# flat through lane can see it and must plan braking normally.
	if edge.wall and (lane*edge.wall>edge.wall_foot(s) or target*edge.wall>edge.wall_foot(s)):
		return 150.
	var line := clampf(target,-6.,6.)
	var axes := edge.sample(s,line).basis
	var force := Dynamics.lateral_limit(grip_factor,wheelbase,mass)*load
	var material := edge.adhesion
	var exit := course.roads[edge.choice(line)] if edge.action=="fork" else null
	var margin := speed*Dynamics.ROAD_RATE*reaction
	var braking := brake_force*.91
	var cap := 150.
	# Keep the preview at 126 m. Longer chords smooth short kinks
	# that a driver on a committed line can take at speed.
	var segment := 126./steps
	for i in steps:
		var reach := segment*(i+1)
		if edge.action=="ramp" and reach>edge.length-s: break
		var point := course.ahead(edge,s,reach,line).basis
		var angle := absf(Dynamics.transport(axes,point))
		axes = point
		if angle<.067: continue
		var radius := segment/angle
		# Estimate a safe approach speed on the intended line. This
		# preview belongs to the opponent, never to steering assist.
		var cold := edge.ice_coverage(s+reach,line)
		if exit and s+reach>edge.length: material=exit.adhesion
		var corner := maxf(31.,sqrt(force*material*(1.-.54*cold)*radius)/Dynamics.ROAD_RATE)
		var room := maxf(0.,segment*i-margin)
		var stop := braking*(1.-Dynamics.ICE_BRAKE*edge.ice_coverage(s+reach*.5,lerpf(lane,line,.5)))
		cap = minf(cap,sqrt(corner*corner+2.*stop*room/Dynamics.ROAD_RATE))
	return cap


# Driver for the opponents. Aim at the lane a short distance ahead,
# allowing for the finite response time of the steering rack and tyres.
# Human input never passes through this controller.
func aim_at(edge: Course.Road,s: float,target: float,delay := 0.) -> float:
	var v := maxf(15.,speed*Dynamics.ROAD_RATE)
	var cold := ice_slip
	var upcoming := edge.ice_coverage(s+v*.31,lerpf(lane,target,.63))
	var preview := maxf(6.,v*(.328*sqrt(inertia)+delay+.089*cold+.076*upcoming))
	var near := edge.sample(s,lane).basis
	var look := course.ahead(edge,s,preview,target,launch_long).basis
	var turn := -Dynamics.transport(near,look)*v/preview
	var lock := maxf(Dynamics.lock_rate(speed,grip_factor*edge.adhesion,wheelbase,slide,mass,brake_load),.6)
	var ahead := clampf((target-lane)*3.76/v,-.407,.407)
	var grip := Dynamics.lateral_grip(speed,v*sin(heading)-lateral_speed,slide,grip_factor*edge.adhesion,mass)*Dynamics.ice_grip(cold)
	var sag := near.x.y*(13. if wall_ride else 9.)
	var lean := clampf((turn+sag/v)/grip,-.238,.238)
	var slip := heading-asin(clampf(lateral_speed/v,-.98,.98))
	var trend := (steering_rate+turn_kick-turn)*(.096*inertia+.57*delay)
	var angle := ahead-heading+lean+.17*(slip-lean)-trend
	var goal := turn+7.86*angle
	if steering_help:
		goal -= Dynamics.correction(steering_help,turn,heading,goal,slide,lock)
	return clampf(goal/lock,-1.,1.)


func air_controls() -> bool:
	return flight>=0. or crest.active


func step(dt: float, time: float) -> void:
	contact_this_step = false
	if finish>0: return
	var edge := road()
	road_id = edge.id
	var s := edge.local_m(fposmod(distance,course.length_m))
	previous_distance = distance
	race_time = time
	if field_contact and (edge.entrance!=field_contact or not field_contact.closed(time)):
		field_contact = null
	if missed_time>0. or air_controls() or reverse_speed>0. or input.recover_tap:
		heading += impact_yaw
		impact_yaw = 0.
		impact_spin = 0.
		impact_turn = 0.
		impact_slip = 0.
	if missed_time>0.:
		_recover_fall(dt)
		return
	reentry = maxf(0.,reentry-dt)
	air.contact_age += dt
	surge = maxf(0.,surge-dt)
	regeneration = maxf(0.,regeneration-dt)
	impact_time = maxf(0.,impact_time-dt)
	if jump.active:
		# A wheel may hang over either flight line. A new burst can
		# bring us into reach between two surveyed arcs.
		if not jump.low.wheels.is_empty(): _activate(jump.low,s)
		if not jump.high.wheels.is_empty(): _activate(jump.high,s)
		if not edge.height and not edge.wheels.is_empty(): _activate(edge,s)
	elif not edge.wheels.is_empty(): _activate(edge,s)
	on_approach = absf(heading)<1.45 and reverse_speed<=0. and flight<0. and ((edge.action=="ramp" and edge.length-s<113.) or edge.on_ramp(s)>.001)
	sequence.tick(dt)
	if on_approach and edge.action=="ramp" and edge.on_ramp(s)>.001 and not field_contact: prepare_combo(edge)
	elif flight<0. and preview_ramp>=0:
		preview_ramp = -1
		sequence.active = -1
	boost_cue = maxf(0.,boost_cue-dt)
	collision = maxf(0,collision-dt)
	reset_cooldown = maxf(0,reset_cooldown-dt)
	landed = maxf(0,landed-dt)
	stunt_pulse = maxf(0,stunt_pulse-dt)
	message_time -= dt
	ring_pulse = maxf(0.,ring_pulse-dt)
	pad_time = maxf(0,pad_time-dt)
	message_ready = maxf(0.,message_ready-dt)
	var full := meter>=tank_capacity
	meter = minf(nitro,meter+dt*211.)
	if not full and meter>=tank_capacity: message_ready = .76
	var old_speed := speed
	if input.recover_tap and not air_controls() and not edge.height and reset_cooldown<=0:
		reverse_speed = 0.
		traversal.reset()
		drift_side = 0.
		crest.reset()
		air.reset()
		lane = 0
		heading = 0
		steering_rate = 0
		turn_kick = 0.
		drift_angle = 0.
		cold_axles = Vector2.ZERO
		ice_slip = 0.
		drift_catch = 0.
		scrape = 0.
		steer = 0
		slide = 0.
		wheelspin = 0.
		side_kick = 0
		lateral_speed = 0
		impact_slip = 0.
		speed = minf(speed,23)
		reset_cooldown = 2
		notify("BACK ON TRACK")
	# Reverse is a real signed displacement along the deck. Never back
	# across a jump, a closed entrance or an ambiguous fork.
	if (human or field_contact) and not air_controls() and not edge.height and not input.recover_tap and speed<.12 and input.brake>.28 and input.gas<.08 and not input.boost:
		reverse_hold += dt
	else:
		reverse_hold = 0.
	if reverse_speed>0. or reverse_hold>=.18:
		_back_up(dt,edge,s)
		traversal.warn(self,dt)
		_line_crossing(dt,time)
		return
	var previous_axes := Basis.IDENTITY
	var along := 0.
	var was_flying := jump.active or edge.height!=0.
	if was_flying:
		_airborne(dt,edge,s)
		along = travel
	else:
		previous_axes = edge.sample(s,lane).basis
		if crest.active: _coast_crest(dt,previous_axes)
		else: _drive(dt,edge,s)
		along = _ground_distance(edge,s,previous_axes)
	# Two branches may map the same point to different lap metres. Blend
	# that difference away as we move, preserving order at the crossover.
	station_offset = move_toward(station_offset,0.,absf(along)*.32)
	cross_hold = maxf(0.,cross_hold-dt)
	if jump.active:
		advance_flight(dt)
	else:
		_advance(edge,s,along)
		if missed_time>0.: return
	var after := course.roads[road_id]
	var part := fposmod(distance,course.length_m)
	var next_s := after.local_m(part)
	if not was_flying and not after.height:
		var axes := after.sample(next_s,lane).basis
		var turn := Dynamics.transport(previous_axes,axes)
		# The road moves under the tyres. Both heading and velocity have
		# to change coordinates, even when the steering input is zero.
		var rate := speed*Dynamics.ROAD_RATE
		var forward := road_velocity()
		traversal.transport(forward,lateral_speed,rate,turn)
		heading = traversal.normalized_yaw(heading+turn) if human else clampf(heading+turn,-1.47,1.47)
		lateral_speed = lateral_speed*cos(turn)+forward*sin(turn)
	if not was_flying and not after.openings.is_empty():
		_cross_deck(after,next_s)
		if after.id!=road_id:
			after = course.roads[road_id]
			next_s = after.local_m(fposmod(distance,course.length_m))
	if jump.active:
		flight = jump.phase
		if jump.grounded:
			air_time = jump.elapsed
			launch_long = jump.cleared
			_touchdown(after,next_s)
			jump.reset()
			flight = -1.
			if missed_time<=0.: _confine(after,next_s,dt)
	elif after.height:
		flight = after.fraction(part)
	else:
		if flight>=0: _touchdown(after,next_s)
		flight = -1.
		if missed_time<=0.:
			_run_crest(dt,after,next_s)
			_confine(after,next_s,dt)
	_suspension(dt,(speed-old_speed)/dt,after,next_s)
	traversal.warn(self,dt)
	_line_crossing(dt,time)


func _line_crossing(dt: float,time: float) -> void:
	# Absolute progress is signed. Re-crossing a line we already scored
	# cannot advance the lap counter, including a reverse through the grid.
	if distance >= lap*course.length_m and distance>previous_distance:
		var crossing := time - dt*(distance-lap*course.length_m)/maxf(distance-previous_distance,.0001)
		last_lap = crossing-lap_start
		if Profile.mode==Profile.MULTI_TRIAL: lap_times.append(last_lap)
		lap_start = crossing
		if best_lap<=0 or last_lap<best_lap: best_lap = last_lap
		if lap == Profile.laps:
			finish = crossing
			cue.emit("finish")
			boosting = false
			drift = false
			input.camera_tap = false
			input.look_back = false
			input.gas = 0.
		else:
			lap += 1
			cue.emit("lap")
			notify(("FINAL LAP" if lap==Profile.laps else Lang.text("LAP %d")%lap)+"    "+Profile.format_time(last_lap),2.25)


func _back_up(dt: float,edge: Course.Road,s: float) -> void:
	var target := 13.5*input.brake if reverse_hold>=.18 else 0.
	reverse_speed = move_toward(reverse_speed,target,dt*(11. if target>reverse_speed else (32. if input.gas>.1 else 18.)))
	speed = 0.
	drift = false
	drift_catch = 0.
	drift_side = 0.
	slide = 0.
	cold_axles = Vector2.ZERO
	ice_slip = 0.
	drift_angle = 0.
	wheelspin = 0.
	boosting = false
	boost_ratio = 0.
	pad_time = 0.
	launch_time = 0.
	launch_reserve = 0.
	steer = move_toward(steer,input.steer,dt*6.)
	steering_rate = -steer*minf(reverse_speed*.22,1.43)
	heading = traversal.normalized_yaw(heading+steering_rate*dt)
	traversal.rolling = NAN
	travel = -reverse_speed*Dynamics.ROAD_RATE*dt
	var prev := edge.sample(s,lane).basis
	lateral_speed = -reverse_speed*Dynamics.ROAD_RATE*sin(heading)
	lane += lateral_speed*dt
	var along := travel*cos(heading)
	station_offset = move_toward(station_offset,0.,absf(along)*.32)
	cross_hold = maxf(0.,cross_hold-dt)
	_advance(edge,s,along)
	edge = course.roads[road_id]
	s = edge.local_m(fposmod(distance,course.length_m))
	heading = traversal.normalized_yaw(heading+Dynamics.transport(prev,edge.sample(s,lane).basis))
	_confine(edge,s,dt)
	bend = 0.
	_suspension(dt,0.,edge,s)


func can_boost() -> bool:
	return nitro>0.


func thrust_rate() -> float:
	return 2.03*boost_factor


func jet_limit() -> float:
	return vmax+20.5*boost_factor


func jet_force() -> float:
	# A short press is worth most when pulling away or recovering
	# speed. Near the redline, sustained thrust holds the advantage.
	var load := smoothstep(.7,1.22,speed/vmax)
	return lerpf(74.,38.,load)


func excess_drag(excess: float,effort: float) -> float:
	# Release the jet and the speed above the engine limit bleeds away.
	# Preserve the longer coast of heavy and high-speed chassis without
	# carrying one brief press through several successive corners.
	var drag := 4.25+.58*excess+6.6*effort+6.8*smoothstep(0.,8.,excess)
	drag *= lerpf(pow(1.09/mass,.68),1.,effort)
	if chassis==Vehicle.Chassis.SPEED: drag*=lerpf(.88,1.,effort)
	return drag


func jet_cost() -> float:
	return NITROX_COST/boost_factor


func _boost(dt: float) -> void:
	# Spend only the fraction of this step for which fuel is available.
	# Released, partially charged and empty tanks all behave continuously.
	launch_time = maxf(0.,launch_time-dt) if input.gas>.1 and input.brake<.1 else 0.
	var free := pad_time>0. or launch_time>0.
	var cost := jet_cost()
	boost_used = minf(dt,nitro/cost) if input.boost and not free else 0.
	var fired := boost_used>0.
	if fired:
		nitro = maxf(0.,nitro-boost_used*cost) if boost_used==dt else 0.
		meter = minf(meter,nitro)
		boost_seconds += boost_used
		if not boosting and boost_cue<=0.:
			cue.emit("boost")
			boost_cue = .14
	boost_ratio = 1. if free else boost_used/dt
	boosting = free or fired


func _coast_crest(dt: float,axes: Basis) -> void:
	# Keep take-off momentum. Steering, engine and brakes have no
	# contact patch to push against. Only the jet can add thrust.
	_boost(dt)
	var drive := dt*boost_ratio
	launch_reserve = clampf(launch_reserve+drive*thrust_rate()-(dt-drive)*1.21,0.,1.38)
	var limit := jet_limit()
	var above := maxf(0.,speed-vmax)
	var gravity := axes.z.y*9.81
	var thrust_step := minf(maxf(0.,limit-speed),jet_force()*drive)
	speed = maxf(0.,speed+(gravity-1.42-.116*above)*dt+thrust_step)
	travel = speed*Dynamics.ROAD_RATE*dt
	bend = 0.
	drift = false
	slide_time = 0.
	drift_catch = maxf(0.,drift_catch-dt)
	steer = move_toward(steer,0.,6.*dt)
	wheelspin = move_toward(wheelspin,0.,dt*34.)
	heading += (turn_kick+steering_rate)*dt
	steering_rate *= exp(-dt*5.2)
	turn_kick *= exp(-dt*2.7)
	side_kick = move_toward(side_kick,0.,dt*3.)
	lane += (lateral_speed+side_kick)*dt


func road_velocity() -> float:
	if reverse_speed>0.: return -reverse_speed*Dynamics.ROAD_RATE*cos(heading)
	var pace := speed*Dynamics.ROAD_RATE
	if human and absf(heading)>.86: return traversal.along(heading,pace,lateral_speed)
	return sqrt(maxf(0.,pace*pace-lateral_speed*lateral_speed))


func _run_crest(dt: float,edge: Course.Road,s: float) -> void:
	var along := road_velocity()
	var ready := along>0. and absf(heading)<1.38 and landed<=0. and reentry<=0. and scrape<=0. and collision<=0.
	var contact := crest.run(dt,edge,s,along,mass,ready,input.roll,input.flip,steering_rate)
	if contact<=0.: return
	# A brief compression and steering load, without a stunt reward.
	heave_velocity -= clampf(contact*.238,.33,1.96)
	pitch_velocity -= minf(.56,contact*.077)


func takeoff_energy(automatic: bool) -> float:
	# Carry recent engine work into the jump. A high entry speed helps,
	# while a side slide or a slow approach gives up some forward impulse.
	var run := speed*maxf(0.,cos(heading))
	var surplus := smoothstep(80.,102.,run)*.188
	var grip := lerpf(.54,1.,smoothstep(41.,84.,run))
	var strip := .096 if automatic else 0.
	return clampf(launch_reserve*grip+surplus+strip,0.,1.38)


func _ground_distance(edge: Course.Road,s: float,axes: Basis) -> float:
	var velocity := speed*Dynamics.ROAD_RATE
	if velocity<.0001: return 0.
	var ratio := clampf(lateral_speed/velocity,-.988,.988)
	var along := travel*sqrt(1.-ratio*ratio)
	if human and absf(heading)>.86: along = travel*road_velocity()/velocity
	# Wall lanes are distances along the unfolded surface. A receding
	# handrail only changes the motion when it touches the vehicle.
	# An inside line travels fewer metres for the same change in station.
	# Measure the actual lane, since the width may vary on banked curves.
	if absf(lane)>.11 and not edge.wall:
		var a := maxf(0.,s-.82)
		var b := minf(edge.length,s+.82)
		var chord := edge.sample(a,lane).origin-edge.sample(b,lane).origin
		along /= clampf(chord.dot(axes.z)/(b-a),.78,1.38)
	return along


func _drive(dt: float, edge: Course.Road, s: float) -> void:
	var ramp := edge.on_ramp(s) if absf(heading)<1.45 else 0.
	# Grip depends on the individual tyres, not the car centre. Use a
	# short relaxation time on contact and let a loaded tyre regain
	# grip progressively on the dry side. The steering rack stays free.
	if edge.frost or ice_slip>0.:
		var contact := edge.frozen_axles(s,lane,yaw,Vehicle.FRONT_AXLE[model],Vehicle.REAR_AXLE[model],Vehicle.TYRES[model])
		contact *= smoothstep(2.5,15.7,speed)
		var take := 1.-exp(-dt*56.)
		var release := 1.-exp(-dt*14.2)
		cold_axles.x = lerpf(cold_axles.x,contact.x,take if contact.x>cold_axles.x else release)
		cold_axles.y = lerpf(cold_axles.y,contact.y,take if contact.y>cold_axles.y else release)
		if cold_axles.length_squared()<.000001: cold_axles = Vector2.ZERO
		ice_slip = .42*cold_axles.x+.58*cold_axles.y
	var cold := ice_slip
	for pad in edge.pads:
		var code := int(pad.z)+lap*100
		if absf(heading)<1.45 and code!=last_pad and absf(pad.x-s)<5.4 and absf(pad.y-lane)<3.15:
			last_pad = code
			pad_count += 1
			pad_time = burst_length
			# One sustained field on Mistfall Pass. More inertia consumes
			# the extra impulse sooner. The regular burst is never reduced.
			if edge.pad_extension>0.:
				var response := minf(1.,.88/mass)
				pad_time += edge.pad_extension*response*response
			cue.emit("boost")
			notify("TURBO",.72)
	_boost(dt)
	var drive := dt*boost_ratio
	launch_reserve = minf(1.38,launch_reserve+drive*thrust_rate())
	launch_reserve = maxf(0.,launch_reserve-(dt-drive)*1.21-input.brake*dt*3.47)
	# Respond promptly to a deliberate correction while the turnout is
	# still open. Analogue inputs retain their full steering range.
	var crossing := s<edge.common[int(input.steer>0.)] and absf(input.steer)>.56 and cross_hold<=0.
	var reversing := steer*input.steer<-.08
	var rack := Dynamics.rack_rate(speed,inertia,crossing or reversing,absf(input.steer)<.12)
	# Take up the first few degrees of steering promptly. Most of the
	# travel still needs a sustained input, especially under heavy load.
	if not reversing and absf(input.steer)>.12:
		rack *= 1.+.52*(1.-smoothstep(.0,.46,absf(steer)))*inverse_lerp(.55,1.22,inertia)
	steer = move_toward(steer,input.steer,dt*rack)
	# A brief pull primes the rear axle while the steering rack catches up.
	# Holding throttle and steering sustains a slide without another button.
	var eligible := ramp==0. and speed>20. and input.brake<.12
	drift_catch = .19 if eligible and input.drift else maxf(0.,drift_catch-dt)
	var catching := drift_angle*input.steer<-.008
	if not eligible or catching or absf(input.steer)<.09 or (not input.drift and input.gas<.12):
		drift_side = 0.
		if not eligible or catching or absf(input.steer)<.09: drift_catch = 0.
	if drift_catch>0. and not catching and absf(input.steer)>.13 and (input.drift or input.gas>=.12):
		drift_side = int(signf(input.steer))
	var requested := drift_side!=0 and input.steer*drift_side>.085
	var demand := Dynamics.slide_demand(steer,speed,setup.x) if requested and steer*drift_side>0. else 0.
	if drift and requested and steer*drift_side>.085: demand = maxf(demand,.047)
	var build := 6.32*setup.x/sqrt(inertia)
	var restore := grip_factor*edge.adhesion*setup.y*(9.6 if catching else 5.26)*(1.-.28*cold)
	slide = move_toward(slide,demand,dt*(build if demand>slide else restore))
	drift = demand>.039 and slide>.025
	if drift and collision<=0:
		drift_seconds += dt
		slide_time += dt
		clean_drift = maxf(clean_drift,slide_time)
	else:
		slide_time = 0.
	var bank := edge.lift(s)
	wall_ride = absf(bank)>.35 and lane*signf(bank)>edge.width(s)+3.
	if wall_ride: wall_time += dt
	if drift or wall_ride:
		var charge := lerpf(.62,5.75,slide) if drift else 7.
		if drift and chassis==Vehicle.Chassis.DRIFT: charge*=1.22
		charge_nx(dt*charge)
	var wheels := edge.sample(s,lane).basis
	var reward := smoothstep(0.,.78,surge)
	var brake := input.brake
	brake_load = lerpf(brake_load,brake,1.-exp(-dt*12.))
	var side_angle := heading if absf(heading)<=PI*.5 else signf(heading)*(PI-absf(heading))
	var grade := wheels.z.y
	if human and absf(heading)>.86:
		grade = lerpf(grade,grade*cos(heading)-wheels.x.y*sin(heading),smoothstep(.86,1.28,absf(heading)))
	# Load transfers forwards on the brakes and rearwards under power.
	# Only reduce tyre forces. Gravity and direct NitroX thrust are separate.
	var braking := brake_force*(1.-Dynamics.ICE_BRAKE*(.64*cold_axles.x+.36*cold_axles.y))
	var torque_at_road := thrust*(1.-Dynamics.ICE_DRIVE*(.32*cold_axles.x+.68*cold_axles.y))
	var acceleration := Dynamics.acceleration(speed,torque_at_road,input.gas,brake,grade,reward,braking)
	if slide>.0:
		acceleration -= slide*(3.12+1.61*absf(side_angle)+1.4*mass)
	var spin_load := (1.-smoothstep(0.,18.,speed))*maxf(0.,acceleration-28.)*.92+slide*7.
	wheelspin = move_toward(wheelspin,spin_load,dt*128.)
	if collision>0:
		if contact_slot<0: acceleration = minf(acceleration,0.0)
		else: acceleration -= maxf(0.,acceleration)*impact_strength*.73*smoothstep(.04,.24,collision)
	scrape=maxf(0.,scrape-dt)
	if scrape>0. and lane*side_angle>0. and input.steer*signf(lane)*signf(cos(heading))>-.18:
		acceleration = minf(acceleration,3.8-maxf(0.,speed-7.)*minf(2.28,absf(side_angle)*2.65))
	if ramp>0.:
		if not ramp_latched:
			ramp_latched = true
			approach_speed = speed
		# A passive strip supplies a safe baseline for the lower deck.
		# It has no authority over the upper exit or the fuel supply.
		if not field_contact and speed<59. and input.brake<.2: speed = minf(59.,speed+dt*181.)
		# The pressure strip is beyond the open panel, never on a shared
		# approach. Feed the driven wheels only, not the jump reservoir.
		if edge.induction>0. and s>edge.field_m+1. and not field_contact and not edge.entrance.closed(race_time) \
				and input.gas>.1 and input.brake<.1 and collision<=0. and scrape<=0. and absf(heading)<.65:
			var limit := minf(edge.induction,jet_limit())
			if speed<limit: speed = move_toward(speed,limit,176.*dt*input.gas)
		launch_long = takeoff_energy(edge.automatic)>.94
	else:
		ramp_latched = false
		launch_long = takeoff_energy(edge.automatic)>.94 if on_approach else false
	var braking_from := speed
	if boosting and brake<.12:
		var target := jet_limit()
		var engine := jet_force()
		if scrape>0. and lane*side_angle>0. and input.steer*signf(lane)*signf(cos(heading))>-.18:
			engine *= .28
		var acceleration_step := engine*boost_ratio-maxf(0.,-acceleration)*(1.-boost_ratio)
		speed = minf(maxf(speed,target),maxf(0.,speed+acceleration_step*dt))
	else:
		# A front axle sliding towards the outside of a corner scrubs
		# speed. Countersteering or easing off restores the rolling grip.
		var scrub := smoothstep(.064,.33,absf(tire_slip))*(1.-slide*.71)*(1.-.78*cold)
		var effort := smoothstep(.42,1.7,absf(steering_rate))
		# At walking speed a large slip angle can mean just a few cm/s
		# of tyre scrub. The engine can still pull the car off a barrier.
		acceleration -= scrub*11.4*smoothstep(0.,8.,speed)+effort*1.73
		var cruise := vmax-effort*corner_loss*(1.-.58*slide)-scrub*6.8+6.6*reward
		# Carry excess speed out of a boost. Braking always takes priority.
		var excess := maxf(0.,speed-cruise)
		var loss := excess_drag(excess,effort)
		speed = clampf(speed+acceleration*dt,0,maxf(cruise,speed-dt*loss))
	if input.brake>.08 and not (boosting or requested or input.drift or wall_ride) and slide<.12 and collision<=0. and scrape<=0. and ramp==0.:
		var amount := Dynamics.recovery(mass,chassis==Vehicle.Chassis.TRUCK,braking_from,speed,input.brake,brake_force,dt)
		amount = minf(amount*charge_rate,tank_capacity-nitro)
		if amount>.0:
			nitro += amount
			recovered += amount
			regeneration = .31
	travel = speed*Dynamics.ROAD_RATE*dt
	bend = course.curvature(edge,s,travel)
	var velocity := speed*Dynamics.ROAD_RATE
	var lock := Dynamics.lock_rate(speed,grip_factor*edge.adhesion,wheelbase,slide,mass,brake_load)*(1.+.105*reward)
	var torque := steer*lock
	var face := 1. if s<=edge.field_m else -1.
	var near_panel := field_contact and absf(edge.field_m-s)<bound+1. and speed<18. and cos(heading)*face>.12
	var help := support.correction(self,edge,s,wheels,lock) if steering_help>0 and not near_panel else 0.
	# Parking turns are deliberate steering. Let go of the wheel on a
	# normal line and all assist levels keep their usual behaviour.
	if human and steering_help:
		var turning := (1.-smoothstep(20.,40.,speed))*smoothstep(.48,.88,absf(input.steer))
		help *= (1.-turning)*(1.-smoothstep(.66,1.08,absf(heading)))
	var target_yaw := clampf(torque+help,-lock,lock)
	# Released steering must preserve the impact angle. Throttle by
	# itself should never aim the car along the road or around the gate.
	var turning_clear := near_panel and input.gas>.1 and absf(steer)>.08 and absf(input.steer)>.08
	if turning_clear:
		# The driven wheels can turn the nose along a flat stop even
		# though forward speed (and therefore the normal rack rate) is zero.
		var angle_limit := 1.24*tanh(steer*3.1)+(PI if face<0. else 0.)
		target_yaw = clampf(angle_difference(heading,angle_limit)*4.,-2.2,2.2)*input.gas/sqrt(inertia)
	var response := lerpf(17.75,15.78,slide)/sqrt(inertia)
	if crossing or reversing: response = 22.4/sqrt(inertia)
	elif absf(input.steer)<.12: response = 19.2/sqrt(inertia)
	steering_rate = lerpf(steering_rate,target_yaw,1.-exp(-dt*response))
	# A shunt at a rear corner can yaw the body without turning the
	# front tyres into the other driver. Let tyre forces settle that
	# rotation instead of integrating every rub into a permanent turn.
	var turn := (steering_rate+turn_kick-impact_spin)*dt
	turn_kick = (turn_kick-impact_spin)*exp(-dt*5.7)
	if impact_spin!=0. or impact_yaw!=0.:
		impact_yaw += impact_spin*dt
		impact_spin = (impact_spin-dt*116.*impact_yaw)*exp(-dt*17.)
		if absf(impact_spin)+absf(impact_yaw)<.0001:
			impact_spin = 0.
			impact_yaw = 0.
		turn_kick += impact_spin
	if impact_turn!=0.:
		var step_angle := impact_turn*(1.-exp(-dt*22.))
		turn += step_angle
		impact_turn -= step_angle
		if absf(impact_turn)<.00001: impact_turn = 0.
	heading = traversal.normalized_yaw(heading+turn)
	var torque_load := 1.+.10*input.gas if chassis==Vehicle.Chassis.MUSCLE else 1.
	var angle := (.12+.27*absf(steer)+.035*absf(steering_rate))*setup.x*torque_load
	var beta := signf(steer)*slide*minf(.555,angle) if not catching else 0.
	var damping := (8.65 if drift else (15.8 if catching else 11.7)*setup.y)/sqrt(inertia)
	drift_angle = lerpf(drift_angle,beta,1.-exp(-dt*damping))
	# A tyre steers its own velocity. Neither force uses the road's
	# centreline as a target. Preserve the angle when the rack unwinds.
	var desired := velocity*sin(heading)
	var slip := lateral_speed-desired
	var grip_bonus := (1.+.25*reward)*Dynamics.ice_grip(cold)
	var relax := Dynamics.lateral_grip(speed,slip,slide,grip_factor*edge.adhesion,mass)*grip_bonus
	if impact_slip!=0.:
		# Mass has already set the velocity change at contact. Applying
		# the slower turn-in of a heavy body to this slip as well can
		# push it farther than a lightweight. Only dissipate the part
		# of the impulse still present in the current tyre slip.
		var kick := clampf(impact_slip,minf(0.,slip),maxf(0.,slip))
		# Tyres need some time to take the load again after a side hit.
		# Recover sooner when deliberately steering away from the contact.
		var recover := smoothstep(.05,.85,input.steer*signf(kick))
		var damping_load := lerpf(1.,.47,smoothstep(.45,2.1,absf(kick)))
		var impact_rate := Dynamics.lateral_grip(speed,slip,slide,1.)*grip_bonus*lerpf(damping_load,1.,recover)
		impact_slip = kick*exp(-dt*impact_rate)
		lateral_speed = desired+(slip-kick)*exp(-dt*relax)+impact_slip
		# Ignore the residual below one millimetre per second.
		if absf(impact_slip)<.001: impact_slip = 0.
	elif turning_clear:
		# Redirect drive force along the tangent only while steering.
		# Traction and the drivetrain still limit the available speed.
		var pull := 12.5*tanh(steer*2.35)*input.gas*face
		lateral_speed = clampf(move_toward(lateral_speed,pull,dt*24.*grip_factor*edge.adhesion),-velocity,velocity)
	else:
		lateral_speed = lerpf(lateral_speed,desired,1.-exp(-dt*relax))
	var bank_g := 9.+4.*smoothstep(.46,.93,absf(wheels.x.y)) if edge.wall else 9.
	lateral_speed -= wheels.x.y*dt*bank_g*minf(1.,speed*.18)
	if velocity<.02 and collision<=0: lateral_speed = 0.
	if human: traversal.traction(heading,velocity,lateral_speed,relax,dt)
	if human and absf(heading)>.86:
		tire_slip = angle_difference(atan2(lateral_speed,road_velocity()),yaw) if velocity>.3 else 0.
	else:
		tire_slip = yaw-asin(clampf(lateral_speed/maxf(velocity,.5),-.994,.994))
	lane += (lateral_speed+side_kick)*dt
	side_kick = move_toward(side_kick,0,dt*21)


# At a fan-shaped wall the diagonal guard can catch the far end of
# a vehicle before its centre reaches the edge. Project the rotated
# overhangs on the guard normal in unfolded track coordinates.
static func wall_clearance(edge: Course.Road,s: float,dimensions: Vector3,angle: float) -> float:
	var touch := Guard.contact(edge,s,edge.wall,dimensions,angle,0.)
	return edge.wall_top(s)-touch.x if is_finite(touch.x) else dimensions.x


# Change coordinates only on actual overlapping pavement. Choosing an
# exit is not a contact. On a merge the same road can be reached from
# the far end of another link, so use a separate hint for each overlap.
func _cross_deck(edge: Course.Road,s: float) -> void:
	var direction := signf(lane)
	if not direction or edge.openings.is_empty(): return
	var side := int(direction>0.)
	var remaining := edge.side_width(s,lane)-absf(lane)
	var committed := remaining<.15
	if not committed:
		if s<3. or s>=edge.common[side] or absf(lane)<1.25 or cross_hold>0.: return
		# On the shared part of a fork a curved centreline can slide
		# under a car faster than the tyres can respond. Keep its chosen
		# frame while steering back into it. Crossing the physical edge
		# above always takes priority, regardless of steering input.
		if direction*input.steer<-.15: return
		var cross_speed := direction*(lateral_speed+side_kick)
		if cross_speed<.5 or (cross_speed<3.2 and direction*steer<.18): return
	if edge.guard(s,direction)>=Course.GUARD_CONTACT: return
	var here := edge.sample(s,lane)
	var best := -1
	var room := remaining+(.03 if committed else .24)
	var receiver := Vector2.ZERO
	var turn := 0.
	for mouth in edge.openings:
		if mouth.side!=side or s<mouth.begin-.35 or s>=mouth.end+.35: continue
		var other := course.roads[mouth.road]
		if not committed and other.id!=edge.nearby[side]: continue
		var target := other.local_point(here.origin,mouth.station(s))
		if other.entrance and other.entrance!=edge.entrance and other.entrance.closed(race_time):
			# Allow the shared asphalt in front of a closed branch. A
			# coordinate switch behind the wall must never bypass it.
			if not committed or (other.field_m>=0. and target.x>=other.field_m): continue
		if target.x<.01 or target.x>=other.length-.01: continue
		var margin := other.side_width(target.x,target.y)-absf(target.y)
		if margin<room or (not committed and margin<.25): continue
		var there := other.sample(target.x,target.y)
		if here.origin.distance_squared_to(there.origin)>(.041 if committed else .0025): continue
		if here.basis.y.dot(there.basis.y)<.98: continue
		var shift := atan2(-there.basis.z.dot(here.basis.x),there.basis.z.dot(here.basis.z))
		if not committed:
			if absf(heading-shift)>.73: continue
			if target.x>=other.common[1-side]: continue
		elif not human and absf(heading-shift)>1.47: continue
		# Do not step through the nose of a divider seen from the other
		# ribbon, even if part of the tyre patch still lies on the seam.
		if target.y*direction<0. and margin<bound and other.guard(target.x,target.y)>=Course.GUARD_CONTACT:
			if absf(target.y)>Guard.contact(other,target.x,signf(target.y),hull,yaw-shift,race_time).x: continue
		best=other.id
		room=margin
		receiver=target
		turn=shift
	if best<0: return
	var other := course.roads[best]
	var there := other.sample(receiver.x,receiver.y)
	var before := here.basis*Basis(Vector3.UP,-heading)
	var after := there.basis*Basis(Vector3.UP,turn-heading)
	surface_change = (before*after.transposed()).get_rotation_quaternion()
	var rate := speed*Dynamics.ROAD_RATE
	var forward := road_velocity()
	traversal.transport(forward,lateral_speed,rate,-turn)
	lateral_speed = lateral_speed*cos(turn)-forward*sin(turn)
	side_kick *= cos(turn)
	impact_slip *= cos(turn)
	heading = traversal.normalized_yaw(heading-turn)
	lane = receiver.y
	var delta := other.at(receiver.x)-edge.at(s)
	distance += delta
	previous_distance += delta
	station_offset -= delta
	previous_road = -1
	road_id = other.id
	cross_hold = CROSS_TIME
	if not edge.neighbours(other.id) or s>=edge.common[side]: return
	if other.gate and not other.gate.free:
		if other.gate.closed(race_time): return
		shortcuts += 1


# Shared by tyre motion and car-to-car separation. Use the same inner
# face and the same disappearing nose for both collision paths.
func guard_contact(edge: Course.Road,s: float,side: float) -> Vector4:
	if edge.wall and side==edge.wall and edge.gate and not wall_permit and edge.gate.closed(race_time):
		return Vector4(edge.wall_foot(s)-Hull.lateral(hull,yaw,side),0.,edge.wall_gate_height(s),0.)
	return Guard.contact(edge,s,side,hull,yaw,race_time)


func _hit_field(edge: Course.Road,s: float) -> void:
	if not edge.entrance.closed(race_time): return
	if s>=edge.field_m:
		# The other face of the same visible panel must also stop traffic.
		# Resolve on this side of the glass, preserving a turn away from it.
		var stop_back := edge.field_m+Hull.lateral(hull,PI*.5-yaw,-1.)
		if s>=stop_back or distance>=previous_distance: return
		var closing := maxf(0.,-road_velocity()/Dynamics.ROAD_RATE)
		distance += (stop_back-s)*edge.rate
		if field_contact!=edge.entrance or closing>7.:
			hit(1.,0.,-1,Vector2.ZERO,closing)
			cue.emit("field")
		field_contact = edge.entrance
		reverse_speed = 0.
		speed = absf(lateral_speed)/Dynamics.ROAD_RATE
		traversal.rolling = 0.
		impact_slip = 0.
		drift = false
		launch_reserve = 0.
		crest.reset()
		boosting = false
		boost_ratio = 0.
		pad_time = 0.
		return
	if distance<previous_distance: return
	# Test the leading corner of the rounded hull against the exact
	# transverse station used by the mesh, including angled approaches.
	var nose := Hull.lateral(hull,PI*.5-yaw,1.)
	if s+nose<edge.field_m: return
	var stop := edge.field_m-nose
	distance -= (s-stop)*edge.rate
	var pace := speed*Dynamics.ROAD_RATE
	var approach := sqrt(maxf(0.,pace*pace-lateral_speed*lateral_speed))/Dynamics.ROAD_RATE
	var fresh := field_contact!=edge.entrance or approach>7.
	if fresh:
		hit(1.,0.,-1,Vector2.ZERO,approach)
		cue.emit("field")
		notify("ENTRY BLOCKED",1.14)
	# Reflect a small part of the closing velocity through the real reverse
	# gear. The driver can steer, keep braking or pull away on this deck.
	field_contact = edge.entrance
	if fresh:
		reverse_speed = minf(11.,approach*.128)
		side_kick = clampf((lateral_speed+side_kick)*.65,-9.,9.)
		lateral_speed = 0.
		steering_rate *= .42
	else:
		reverse_speed = 0.
	speed = absf(lateral_speed)/Dynamics.ROAD_RATE
	impact_slip = 0.
	crest.reset()
	pad_time = 0.
	launch_reserve = 0.
	boosting = false
	boost_ratio = 0.
	drift = false
	preview_ramp = -1
	sequence.active = -1


func _confine(edge: Course.Road,s: float,dt: float) -> void:
	if edge.field_m>=0.: _hit_field(edge,s)
	if edge.wall and edge.gate and not edge.gate.free:
		var foot := edge.wall_foot(s)
		var side := float(edge.wall)
		var boundary := foot-Hull.lateral(hull,yaw,side)-.081
		var on_bank := lane*side
		# Commit while the first wheels cross, at any point along this wall.
		# An expiring timer must never teleport a car already above the gate.
		if wall_permit and on_bank<boundary-.14:
			wall_permit = false
			wall_access = false
		if not wall_permit and on_bank>boundary:
			if edge.gate.closed(race_time):
				lane = side*boundary
				lateral_speed -= side*maxf(0.,lateral_speed*side)
				side_kick -= side*maxf(0.,side_kick*side)
				if sin(heading)*side>.04:
					if scrape<=0.:
						cue.emit("field")
						notify("GATE CLOSED   •   FIND THE FIRE WHEEL",.99)
					scrape = .18
					heading = traversal.normalized_yaw(heading-side*signf(cos(heading))*minf(sin(heading)*side,.092))
				return
			wall_permit = true
		if wall_permit and on_bank>edge.width(s)+.5: wall_access = true
		if wall_access and not wall_counted:
			wall_counted = true
			shortcuts += 1
	var towards := signf(lane)
	if not towards: return
	var margin := edge.side_width(s,lane)-absf(lane)
	if not edge.wall and margin>bound+1.47: return
	var guard := guard_contact(edge,s,towards)
	if guard.x==INF:
		# No active segment under the vehicle. An unsupported departure
		# beyond the last tyre gets the normal fall and recovery sequence.
		if margin< -maxf(1.35,hull.x) and not _supported(edge,s):
			_fall_from_crest(edge.sample(s,lane).basis)
		return
	if absf(lane)<=guard.x: return
	if crest.active and not edge.wall:
		var outward := (lateral_speed+side_kick)*towards
		if outward>14. and crest.height>guard.z+.045: crest.leaving=true
		if crest.leaving and outward>0.:
			if margin<=0. and not _supported(edge,s):
				_fall_from_crest(edge.sample(s,lane).basis)
			return
	var side := -towards
	var pace := speed*Dynamics.ROAD_RATE
	var along := road_velocity()
	var norm := sqrt(1.+guard.y*guard.y)
	var approach := maxf(0.,(towards*(lateral_speed+side_kick)-along*guard.y)/norm)
	# A divider tip can meet the front bumper almost square on. Find
	# contact within this physics step instead of ejecting the entire
	# half-width of the car sideways. Glide around the nose over several
	# ticks without changing branch or going back over a timing line.
	var depth := absf(lane)-guard.x
	var give := maxf(dt*4.8,dt*(5.+approach))
	if guard.w>.1 and depth>give:
		var step := minf(s,maxf(0.,(distance-previous_distance)/edge.rate))
		# A rotated bumper can also touch the middle of a continuous rail,
		# especially on landing. Only rewind if the preceding position
		# actually clears a nose. Otherwise resolve sideways at this station.
		if step>.001 and Guard.contact(edge,s-step,towards,hull,yaw,race_time).x>=absf(lane)-give:
			var lo := 0.
			var hi := step
			for i in 8:
				var back := (lo+hi)*.5
				var contact := Guard.contact(edge,s-back,towards,hull,yaw,race_time)
				if absf(lane)-contact.x>give: lo=back
				else: hi=back
			distance -= lo*edge.rate
			travel = maxf(0.,travel-lo)
			guard.x = absf(lane)-give
			approach = maxf(approach,along*.78*smoothstep(.04,.4,lo/maxf(.001,step)))
	var incidence := clampf(approach/maxf(pace,.5),0.,1.)
	var fresh := scrape<=0. or last_rail!=towards
	var penalty := rail_loss(incidence,approach)
	var closing_wall := edge.wall==towards and guard.y<-.048
	if wall_ride and not closing_wall: penalty *= .62
	if speed>2. and fresh:
		hit(penalty,side,-1,Vector2.ZERO,approach)
		if closing_wall:
			# The front corner hits first when the bank runs out. Resolve
			# some of the impulse in pitch and yaw while leaving the driver
			# free to steer off the panel before (or after) the impact.
			var bite := smoothstep(.08,.72,incidence)
			pitch_velocity -= bite*1.12
			turn_kick = clampf(turn_kick+side*bite*1.32,-2.14,2.14)
	var limit := maxf(0.,guard.x-(.018 if fresh else .004))
	# A tyre landing on top of a rail can overlap it by much more than
	# one tick of sideways travel. Shed this overhang while sliding off,
	# still applying the collision on the first frame of actual contact.
	if not edge.wall and (air.contact_age==0. or (not fresh and air.contact_age<.24)):
		var slide_off := 11.6+maxf(0.,towards*(lateral_speed+side_kick))
		limit = maxf(limit,absf(lane)-slide_off*dt)
		if air.contact_age==0. and depth>.035:
			var load := smoothstep(.035,.68,depth)
			roll_velocity += towards*load*1.86
			heave_velocity += load*1.74
	last_rail=towards
	lane=towards*limit
	stumble_rail(side,approach,incidence,fresh,dt,guard.y)


func _supported(edge: Course.Road,s: float) -> bool:
	var point := edge.sample(s,lane).origin
	for opening in edge.openings:
		if opening.side!=int(lane>0.) or s<opening.begin-.35 or s>opening.end+.35: continue
		var other:=course.roads[opening.road]
		var xy:=other.local_point(point,opening.station(s))
		if absf(xy.y)>other.side_width(xy.x,xy.y)+hull.x: continue
		if point.distance_squared_to(other.sample(xy.x,xy.y).origin)<.11: return true
	return false


static func rail_loss(incidence: float,approach: float) -> float:
	# A grazing rub sheds a little paint. Turning into the barrier at
	# speed dissipates energy rapidly, leaving a useful recovery burst.
	var fraction := .031+.48*incidence+.39*incidence*incidence
	return minf(.69,fraction)*smoothstep(.01,2.4,approach)


func stumble_rail(side: float,approach: float,incidence: float,fresh: bool,dt: float,slope := 0.) -> void:
	# The normal impulse changes the tyre velocity immediately. Hitting
	# the nose turns the chassis over time. Do not copy the guard's tangent
	# into the steering angle: a pinned car needs countersteer to break free.
	var into := maxf(0.,-side*(heading if absf(heading)<1.2 else sin(heading)))
	var restitution := lerpf(.32,.10,incidence) if fresh else .066
	var outgoing := minf(10.,approach*restitution)
	var tangential := side*(lateral_speed+side_kick)
	if absf(slope)>.0001:
		var pace := speed*Dynamics.ROAD_RATE
		var along := road_velocity()
		tangential += slope*along
		outgoing *= sqrt(1.+slope*slope)
		# The departing impulse is normal to the sloping shoulder.
		lateral_speed=side*(maxf(tangential,outgoing)-slope*along)
		lateral_speed=clampf(lateral_speed,-pace*.87,pace*.87)
	else:
		lateral_speed=side*maxf(outgoing,tangential)
	impact_slip = 0.
	side_kick = 0.
	if fresh:
		var angular := minf(1.63,minf(into*3.82,approach*.074))
		if absf(heading)>1.2: angular *= clampf(cos(heading)*2.76,-1.,1.)
		turn_kick = clampf(turn_kick+side*angular,-2.14,2.14)
		steering_rate -= side*minf(0.,steering_rate*side)*.44
	else:
		var pressure := maxf(incidence,smoothstep(.03,.44,into))
		speed *= exp(-dt*(.24+2.35*pressure)*smoothstep(3.,26.,speed))
	scrape = .146


func _advance(edge: Course.Road,s: float,metres: float) -> void:
	var base := floorf(distance/course.length_m)*course.length_m
	s += metres
	if s<0.:
		traversal.retreat(self,edge,s)
		return
	while s>=edge.length:
		if reverse_speed>0. and edge.action=="ramp":
			s = edge.length-.001
			reverse_speed = 0.
			travel = 0.
			break
		s -= edge.length
		previous_road = edge.id
		var selection := lane
		# A split lying only two metres past the line gives a stationary
		# car too little time to move a full tyre width. Honour steering.
		if edge.length<9. and edge.action=="fork" and absf(input.steer)>.42 and absf(lane)<2.35:
			selection = input.steer*3.1
		var candidate := edge.choice(selection,launch_long)
		wall_access = false
		wall_counted = false
		wall_permit = false
		if edge.id==course.last: base += course.length_m
		if edge.action=="fork":
			var requested := candidate
			candidate = course.permitted(edge,candidate,race_time)
			# A shared entrance does not signal a collision. Only the
			# visible transverse glass can stop a car.
			var branch := course.roads[candidate]
			if candidate==requested and branch.gate and not branch.gate.free and not branch.wall:
				shortcuts += 1
		var from := edge
		edge = course.roads[candidate]
		if human and edge.entries.size()>1: traversal.incoming[candidate] = from.id
		if edge.height:
			traversal.rolling = NAN
			crest.reset()
			prepare_combo(from)
			preview_ramp = -1
			air_count += 1
			fall_lead = 0.
			lip_speed = speed
			launch_pace = minf(lip_speed,jet_limit()) if from.induction>0. else 0.
			launch_long = edge.height>0
			var initial := takeoff_energy(from.automatic)
			if not ramp_latched: approach_speed = speed
			powered = launch_reserve>.001
			launch_reserve = 0.
			ramp_latched = false
			air.launch(edge.frames[0].basis,mass,speed,approach_speed,steering_rate+turn_kick,yaw,launch_long)
			jump.configure(course,from)
			var values: Vector4 = Vehicle.GRAVITY[model]
			var up := values.z if edge.low_flight else values.x
			var down := values.w if edge.low_flight else values.y
			var scale := sqrt(1.84/(.46*up+.54*down))
			var fast := flight_budget(from,true)*scale
			var slow := flight_budget(from,false)*scale
			air_time = lerpf(slow,fast,smoothstep(0.,1.,initial))*air.duration_scale
			if not human:
				air.plan(slot,model,lap,course.track_id,edge.id,air_count,Profile.difficulty,air_time)
				# Skilled opponents earn more charge by following their own
				# sequence, with individual timing and only if it fits.
				var skill := Profile.difficulty
				var attempt := posmod(slot*11+model+lap*3+edge.id+air_count*7,10)
				# Preserve the pilots who deliberately keep the car level.
				if air.bot_first and attempt<[0,4,10][skill] and air_time>(TAU/sequence.Air.PITCH_RATE)*sequence.count()+.25:
					air.bot_first = sequence.pattern.x
					air.bot_next = sequence.pattern.y
					air.bot_rate = .95+.006*attempt
					air.bot_wait = minf(air.bot_wait,.05+.017*attempt)
				elif sequence.count()==1:
					# A free attempt on a single-turn task leaves time to settle.
					air.bot_next = 0
			jump.launch_base = base
			jump.launch(initial,approach_speed,speed,air.lift,slow*air.duration_scale,fast*air.duration_scale)
			air_time = jump.estimate()
			air_rate = jump.rate
			air_gravity = Vector2(up,down)
			air_pace = flight_pace()
			slide = 0.
			wheelspin = 0.
			drift = false
			wall_ride = false
			# The launch strip grips the tyres as it accelerates them. A small
			# side slip leaves the car in its chosen lane. A hard slide breaks
			# traction and carries the car further across the gap. This impulse
			# has no knowledge of the lane centre, rings or the landing area.
			var release := smoothstep(5.5,18.5,absf(lateral_speed))
			lateral_speed = clampf(lateral_speed*lerpf(.31,1.,release)+side_kick,-19.,19.)
			side_kick = 0.
			steering_rate = 0.
			turn_kick = 0.
			drift_catch = 0.
			drift_side = 0.
			scrape = 0.
			last_stunt = 0
			trick_mask = 0
			slide_time = 0.
			combo = 0
			cue.emit("launch")
			var first := s*lerpf(jump.short_m,jump.long_m,jump.power)/edge.length
			jump.progress(first/maxf(.1,air_rate),0.,0.,lane,0.)
			edge = jump.address
			s = jump.station
	road_id = edge.id
	distance = base + edge.at(s)


# Announce before takeoff. Choose once from the geometry of the two
# possible landings, never from a player's tank or a later boost input.
func prepare_combo(ramp: Course.Road) -> void:
	if preview_ramp==ramp.id and sequence.active>=0: return
	preview_ramp = ramp.id
	# Judge the shortest available arc. Allow two complete pitch turns,
	# one change of axis and a little settling time, even without NitroX.
	var budget := minf(flight_budget(ramp,false),flight_budget(ramp,true))
	var pair := budget>=2.*TAU/sequence.Air.PITCH_RATE+.27
	var school := human and Profile.mode==Profile.SCHOOL and Profile.lesson==3
	sequence.start(air_count+1,course.track_id,slot,school,pair)


# A higher launch rate shortens the actual flight as well as the timing
# available for the task. Use the same geometry for both calculations.
func flight_budget(ramp: Course.Road,charged: bool) -> float:
	var path := course.roads[ramp.exits[0 if charged else 1]]
	var span := path.frames[-1].origin-path.frames[0].origin
	var duration := flight_seconds(span.y,charged)
	var rate := ramp.takeoff.y if charged else ramp.takeoff.x
	if rate<=0.: return duration
	var seconds := Vector2(span.x,span.z).length()/rate
	return minf(duration,maxf(1.37 if charged else 1.26,seconds))


func flight_pace() -> float:
	# Carry the real approach speed through the lower arc. The loss from
	# a hard or sideways touchdown is still applied at tyre contact.
	var normal := lerpf(75.1,102.48,jump.power)+air.pace_delta
	return maxf(normal,launch_pace)+maxf(0.,jump.thrust-1.)*7.


static func flight_seconds(rise: float,charged: bool) -> float:
	var drop := clampf(-rise,-20.,55.)
	var impulse := 62.3 if charged else 55.8
	var gravity := 63.1 if charged else 73.
	var duration := (impulse+sqrt(maxf(0.,impulse*impulse+2.*gravity*drop)))/gravity
	# Raised landings use the shorter, low-gravity arc.
	if charged: duration += lerpf(.026,-.036,smoothstep(0.,39.,drop))
	else: duration += lerpf(.09,-.02,smoothstep(-6.,38.,drop))
	return clampf(duration,1.34,2.67)


func advance_flight(dt: float) -> void:
	var previous := distance
	var old_road := road_id
	jump.progress(dt,dt*boost_ratio,thrust_rate(),lane,air.height)
	air_rate = jump.rate
	air_pace = flight_pace()
	if jump.phase>.0001: air_time = jump.elapsed/jump.phase
	travel = dt*air_rate
	launch_long = jump.cleared or (not jump.crossed and jump.power>.93)
	road_id = jump.address.id
	distance = jump.launch_base+jump.address.at(jump.station)
	if road_id!=old_road:
		previous_road = old_road
		station_offset += previous+travel-distance
	if jump.grounded:
		previous_road = jump.high.id if jump.cleared else jump.low.id


func _airborne(dt: float, edge: Course.Road, s: float) -> void:
	_boost(dt)
	if boost_used>0.: powered = true
	var phase := jump.phase if jump.active else s/edge.length
	travel = dt*air_rate
	bend = 0.
	steer = move_toward(steer,0.,dt*7.2)
	var seconds := jump.elapsed if jump.active else phase*air_time
	var target := minf(153.,Vector2(air_pace,jump.vertical).length()) if jump.active else Dynamics.airborne_velocity(seconds,launch_long,air_gravity,air_pace)
	speed = lerpf(lip_speed,target,smoothstep(.0,.112,seconds))
	# Lateral momentum is fixed at take-off. The same drag applies to
	# every driver and assist level. Only contacts can add a new impulse.
	# Integrate the decay analytically so the landing matches across rates.
	const DRAG := .94
	var decay := exp(-DRAG*dt)
	lane += lateral_speed*(1.-decay)/DRAG
	lateral_speed *= decay
	# Fade only when both the current position and the predicted landing
	# lie beyond the edge. A last-moment hit can still change this result.
	var remain := maxf(0.,(1.-phase)*air_time-dt)
	var forecast := lane+lateral_speed*(1.-exp(-DRAG*remain))/DRAG
	if remain<.46 and absf(lane)>edge.widths[-1]+1.8 and absf(forecast)>edge.widths[-1]+.84:
		fall_lead = minf(.378,fall_lead+dt)
	else: fall_lead = maxf(0.,fall_lead-dt)
	var complete := air.advance(dt,input.roll,input.flip,steering_help if jump.active else 0)
	if steering_help and jump.active and not complete and absf(input.roll)+absf(input.flip)<.035:
		var left := jump.remaining/maxf(jump.rate,1.)
		air.steady(dt,steering_help,jump.receiving,seconds+left,left)
	heading = clampf(heading+air.yaw_rate*dt,-1.38,1.38)
	stunt = air.command
	if complete:
		combo += 1
		trick_mask |= mini(3,absi(complete))
		last_stunt = complete
		var matched := sequence.record(complete)
		stunt_pulse = .7 if matched and sequence.ready() else .32
		cue.emit("trick" if not matched or sequence.ready() else "ring")
	# Reset never interrupts a stunt. Camera and NitroX stay independent.
	input.recover_tap = false


func _touchdown(edge: Course.Road,s: float) -> void:
	crest.reset(.46)
	fall_clearance = 0.
	fall_rotation = Basis.IDENTITY
	jumped |= 1 if launch_long else 2
	ranges = 2 if jumped==3 else 1
	var boosted_long_jump:=launch_long and powered
	powered = false
	var down := edge.sample(s,lane).basis
	var miss := absf(lane)>edge.side_width(s,lane)+.27
	var slip := yaw-atan2(lateral_speed,air_rate)
	var twist := air.land(down,air_time,slip,miss)
	var approach := heading
	heading = clampf(heading+twist,-1.47,1.47)
	landing_yaw = heading-approach
	# Judge the rotations before an unsafe landing clears the trick counters.
	nitro += sequence.land(air,combo,trick_mask==3,nitro,tank_capacity)
	if not air.safe:
		combo = 0
		failed_landings += 1
	best_combo = maxi(best_combo,combo)
	if air.safe:
		if boosted_long_jump:boost_jump=true
		safe_ranges |= 1 if launch_long else 2
		if sequence.grade==sequence.PERFECT: perfect_jumps+=1
	if sequence.qualified: combos += 1
	combo_chain=maxi(combo_chain,sequence.streak)
	if combo>1 and trick_mask==3: mixed_combo = true
	var lost := 1.-air.quality
	var contact := air.contact()
	touchdown_corner = Vector2(-signf(contact.x.y),-signf(contact.z.y))
	landing_force = clampf((speed-lip_speed+15.)/56.+lost*.67,.48,1.72)
	landed = .34
	speed = clampf(air_pace-(.12 if launch_long else 1.34),58.,vmax+25.)*(1.-.56*lost-.107*air.crash_load)
	if not air.safe:
		# Let the body finish righting itself before a manual reset can
		# bypass the contact. No penalty for a clean, unrequested trick.
		reset_cooldown = maxf(reset_cooldown,.2+.43*air.crash_load)
	heave_velocity = -3.48*landing_force
	roll_velocity += clampf(contact.x.y*3.1,-1.62,1.62)
	pitch_velocity -= landing_force*.96+clampf(contact.z.y*1.6,-.59,.59)
	turn_kick = clampf(air.yaw_rate*.56-air.skid_angle*.48,-1.44,1.44)
	if miss:
		var gap := maxf(0.,absf(lane)-edge.side_width(s,lane)-.27)
		var severity := maxf(air.crash_load,smoothstep(0.,9.,gap))
		fall_duration = FALL_TIME+.075+.165*severity
		rescue_speed = 18.-3.*severity
		missed_time = fall_duration-fall_lead
		missed_jumps += 1
		landed = 0.
		# Continue with the incoming velocity outside the deck. There is
		# no tyre spring or gravity-defying level flight after a miss.
		var arc := course.roads[previous_road]
		var last := arc.sample(arc.length,lane)
		var penultimate := arc.sample(arc.length-2.,lane)
		fall_velocity = (last.origin-penultimate.origin)*(.5*air_rate)+down.x*lateral_speed
		fall_velocity.y = minf(-6.,fall_velocity.y-4.*air.lift/air_time)
		tumble = Vector3(air.omega.y,-air.yaw_rate,-air.omega.x)
		pad_time = 0.
		cue.emit("bypass")
	else:
		fall_lead = 0.
		cue.emit("land" if air.safe else "bump")
		if rig:
			rig.touchdown(contact,touchdown_corner,lost,speed*Dynamics.ROAD_RATE)
		if not air.safe: pad_time = 0.
	tricks += combo
	if sequence.redeem():
		surges += 1
		surge = sequence.BONUS_SECONDS
		cue.emit("surge")
	air.command = 0
	combo = 0
	stunt = 0
	stunt_pulse = 0.


func _fall_from_crest(axes: Basis) -> void:
	crest.falls += 1
	fall_duration = FALL_TIME
	rescue_speed = 19.
	missed_time = fall_duration
	fall_lead = 0.
	fall_clearance = crest.height
	fall_rotation = crest.orientation()
	var forward := road_velocity()
	fall_velocity = -axes.z*forward+axes.x*(lateral_speed+side_kick)+axes.y*crest.vertical
	tumble = Vector3(crest.spin.y,-turn_kick,-2.36*signf(lane)-crest.spin.x)
	crest.reset()
	drift = false
	boosting = false
	pad_time = 0.
	cue.emit("bypass")
	notify("OFF TRACK",1.33)


# The chassis and its camera share this displacement until the cut
# back onto the road. Tumble affects only the body, not the horizon.
func fall_offset(advance := 0.) -> Vector3:
	var t := maxf(0.,fall_duration-missed_time-fall_lead)+advance
	return fall_velocity*t+Vector3.DOWN*32.*t*t


func recovery_alpha() -> float:
	if missed_time>0.: return smoothstep(.025,.354,fall_duration-missed_time)
	if fall_lead>0.: return smoothstep(.025,.354,fall_lead)
	return smoothstep(.086,REENTRY_TIME,reentry)


func _recover_fall(dt: float) -> void:
	missed_time = maxf(0.,missed_time-dt)
	travel = 0.
	message_time -= dt
	if missed_time>0.: return
	lane = 0.
	lateral_speed = 0.
	side_kick = 0.
	steering_rate = 0.
	turn_kick = 0.
	heading = 0.
	traversal.reset()
	drift_angle = 0.
	steer = 0.
	speed = rescue_speed
	heave = 0.
	heave_velocity = 0.
	pitch_velocity = 0.
	roll_velocity = 0.
	air.reset()
	crest.reset()
	fall_clearance = 0.
	fall_rotation = Basis.IDENTITY
	launch_reserve = 0.
	slide = 0.
	wheelspin = 0.
	tire_slip = 0.
	cold_axles = Vector2.ZERO
	ice_slip = 0.
	scrape = 0.
	body_roll = 0.
	body_pitch = 0.
	fall_lead = 0.
	reentry = REENTRY_TIME
	reset_cooldown = .9


func _suspension(dt: float,accel: float,edge: Course.Road,s: float) -> void:
	var turn_load := clampf(-bend/maxf(travel,.01)*speed*speed,-82.,82.)
	var lateral_load := clampf((speed*Dynamics.ROAD_RATE*sin(heading)-lateral_speed)/20.,-1.,1.)
	var rolling := smoothstep(.5,12.,speed)
	var bank_target := clampf((turn_load*.00055+steer*(.02+.027*slide)*rolling+lateral_load*.024)*sqrt(mass/1.09)*setup.w,-.098,.098)
	# The front wheel angle is relative to the body, which rotates farther
	# into a drift than the direction of travel. Unwind with the rear axle.
	var caster := clampf(steer-drift_angle*3.18,-1.,1.)
	front_steer = lerpf(front_steer,caster,1.-exp(-dt*37.))
	var pitch_target := clampf(accel*.00087,-.049,.039)
	var compress := -(.014*absf(steer)+.008*slide)*rolling
	if edge.height or air_controls():
		bank_target = 0.
		pitch_target = 0.
		compress = .032
	elif speed>1.:
		var frame := edge.sample(s)
		var rear := course.ahead(edge,s,-1.47).origin
		var front := course.ahead(edge,s,1.47).origin
		compress += clampf((rear+front-frame.origin*2.).dot(frame.basis.y)*.45,-.039,.039)
	roll_velocity += ((bank_target-body_roll)*187.-roll_velocity*16.5/sqrt(setup.z))*dt
	pitch_velocity += ((pitch_target-body_pitch)*217.-pitch_velocity*16.)*dt
	heave_velocity += ((compress-heave)*310.-heave_velocity*19./setup.z)*dt
	body_roll += roll_velocity*dt
	body_pitch += pitch_velocity*dt
	heave += heave_velocity*dt


func coast(dt: float) -> void:
	speed = move_toward(speed,0.,dt*19.)
	input.brake = .35
	steer = move_toward(steer,0.,dt*5.)
	heading = move_toward(heading,0.,dt*1.6)
	collision = maxf(0.,collision-dt)
	slide = move_toward(slide,0.,dt*5.6*grip_factor)
	wheelspin = move_toward(wheelspin,0.,dt*128.)
	travel = speed*Dynamics.ROAD_RATE*dt
	rollout += travel


func pose() -> Transform3D:
	if jump.active: return jump.pose(lane)
	if rollout>0.: return course.ahead(course.roads[course.first],0.,rollout,lane)
	var position := course.frame_at(distance,lane,road_id)
	if flight>=0.: position.origin.y += air.lift_at(flight)+air.height*smoothstep(0.,.137,1.-flight)
	elif crest.active: position.origin += position.basis.y*crest.height
	elif fall_clearance>0.: position.origin += position.basis.y*fall_clearance
	return position


func tyre_support(orientation: Basis,offset: Vector3) -> float:
	# Project each axle's two contact patches onto the landing plane.
	# The lower tyre takes the first load even when the roll is incomplete.
	var span: Vector4 = Vehicle.TYRES[model]
	var front_r: float = Vehicle.FRONT[model]
	var rear_r: float = Vehicle.RADII[model]
	var front := orientation*Vector3(0.,front_r,-Vehicle.FRONT_AXLE[model])
	var rear := orientation*Vector3(0.,rear_r,Vehicle.REAR_AXLE[model])
	var clearance := minf(front.y-front_r-absf(orientation.x.y)*span.x,rear.y-rear_r-absf(orientation.x.y)*span.y)
	# When a landing goes badly wrong, support the roof and the flanks too.
	var roof := orientation.y.y*1.27-absf(orientation.z.y)*.87-absf(orientation.x.y)*hull.x*.73
	return -offset.y-minf(clearance,roof)


func body_frame() -> Transform3D:
	var frame: Transform3D
	if not air_controls() and missed_time<=0. and rollout<=0. and air.contact_age>.069:
		var edge := road()
		var s := edge.local_m(fposmod(distance,course.length_m))
		frame = edge.axle_frame(s,lane,Vehicle.FRONT_AXLE[model],Vehicle.REAR_AXLE[model])
	else:
		frame = pose()
	var turn := Basis(Vector3.UP,-yaw)
	if flight>=0.:
		turn *= air.airborne(frame.basis,flight*air_time)
	elif crest.active: turn *= crest.orientation()
	elif fall_clearance>0.: turn *= fall_rotation
	elif air.contact_age*air.contact_rate<8.: turn *= air.contact()
	# Rotate about the centre of mass while flying. Approaching the deck,
	# switch to the lowest tyre as the pivot without levelling the body.
	var pivot := Vector3(0.,.70,0.)
	var offset := pivot-turn*pivot
	if missed_time>0.:
		var t := maxf(0.,fall_duration-missed_time-fall_lead)
		if tumble.length_squared()>.0001:
			turn = Basis(tumble.normalized(),t*tumble.length())*turn
			offset = pivot-turn*pivot
		offset += frame.basis.transposed()*fall_offset()
	elif flight<0. and air.contact_age*air.contact_rate<8.:
		offset.y += tyre_support(turn,offset)
	elif flight>.72:
		var arc := course.roads[road_id]
		var end := jump.surface.sample(jump.contact) if jump.active else arc.frames[-1]
		var altitude := (frame.origin-end.origin).dot(end.basis.y)
		var height := tyre_support(end.basis.transposed()*frame.basis*turn,offset)
		if absf(lane)<=arc.widths[-1]+.27: offset.y += maxf(0.,height-altitude)
	return frame*Transform3D(turn,offset)


func draw_vehicle(dt: float) -> void:
	rig.transform = body_frame()
	rig.visible = missed_time<=0. or recovery_alpha()<1.
	var in_air := air_controls() or missed_time>0.
	rig.animate(dt,travel,front_steer,body_pitch,body_roll,boosting,in_air,slide,(input.brake>.15 and reverse_speed==0.) or grid_load>.1,collision,wheelspin)
	rig.suspend(heave,course.running_surface if not in_air and air.contact_age*air.contact_rate>3.74 and rollout==0. else null)
	# A failed trick scrapes and smokes at the actual contact point.
	# Save the energy wave for a successful touchdown.
	rig.stunt_effects(dt,pose(),flight,stunt_pulse,landed if air.safe else 0.,launch_long,surge,not human,air_time,landing_force)
