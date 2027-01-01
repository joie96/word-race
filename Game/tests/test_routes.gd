extends SceneTree
## Start on the grid with locked routes. Plan the required sequence of
## jumps and wall rides, then drive it exclusively through normal inputs.
const Profile = preload("res://core/profile.gd")
const Pilot = preload("res://tests/pilot.gd")
const Driver = preload("res://race/driver.gd")
const Course = preload("res://race/course.gd")
const Objects = preload("res://race/objects.gd")
const DT := 1./120.
var course: Course
var props: Objects
var done := 0
var failures := 0
var trace := false


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.mode = Profile.QUICK
	Profile.laps = 3
	Profile.steering[0] = 1
	trace = OS.get_cmdline_user_args().has("--trace")
	run.call_deferred()


# Time-limited keys are part of the routing state. A wall gate leaves the
# floor of a link accessible, but the high wheel is out of reach from there.
func plan(wanted: Course.Relay) -> PackedInt32Array:
	var pending := [[PackedInt32Array([course.last,course.first]),{}]]
	var visited := {}
	while not pending.is_empty():
		var pair: Array = pending.pop_front()
		var route: PackedInt32Array = pair[0]
		var live: Dictionary = pair[1]
		var e := course.roads[route[-1]]
		if e.gate==wanted and live.has(e.id): return route
		var mask := 0
		for i in live: mask |= 1<<i
		if not visited.has(e.id): visited[e.id]={}
		if visited[e.id].has(mask): continue
		visited[e.id][mask] = true
		for w in e.wheels:
			if e.wall and e.gate and not live.has(e.id) and absf(w.lane)>12.: continue
			for i in w.targets: live[i] = w.station+w.duration*61.
		for dest in e.exits:
			var exit := course.roads[dest]
			var expire := {}
			for n in live:
				if live[n]>e.length: expire[n] = live[n]-e.length
			if exit.gate and not exit.wall and not expire.has(dest): continue
			var path := route.duplicate()
			path.append(dest)
			pending.append([path,expire.duplicate()])
	return PackedInt32Array()


func choose(d: Driver,route: PackedInt32Array,idx: int) -> void:
	var road := d.road()
	var s := road.local_m(fposmod(d.distance,course.length_m))
	var controls := d.input
	controls.brake = 0.
	controls.drift = false
	controls.gas = 1.
	controls.boost = false
	controls.roll = 0
	controls.flip = 0
	controls.camera_tap = false
	var offset := 0.
	var aim := 0.
	var wheel_speed := 150.
	var ahead := -s
	for i in range(idx,route.size()):
		var e := course.roads[route[i]]
		if ahead>121.: break
		if e.wall and i==route.size()-1:
			aim = e.wall*21.
			break
		var track_key := false
		for w in e.wheels:
			var delta := ahead+w.station
			if delta>=0. and delta<(155. if e.wall else 119.):
				if not e.wall or not e.gate or not e.gate.closed(d.race_time):
					aim = w.lane
					# A wheel in the centre of a curved runway can be as
					# difficult as one on the far shoulder after a landing.
					if not e.wall and (absf(aim)>4.8 or (e.action=="ramp" and not course.tour.is_empty())):
						wheel_speed = 61.
					track_key = true
		if track_key: break
		ahead += e.length
		if e.action=="ramp" and ahead<34. and i+1<route.size():
			controls.boost = course.roads[route[i+1]].height>0.
			# Some arcs end immediately at a fork. Choose the side of the
			# receiving deck on the ramp, while the tyres still have grip.
			if i+3<route.size():
				var exit := course.roads[route[i+2]]
				if exit.action=="fork" and exit.length<9.:
					var pick := exit.exits.find(route[i+3])
					aim = (float(pick)/(exit.exits.size()-1)*2.-1.)*1.12
			if not controls.boost:
				controls.brake = 1.
				controls.gas = 0.
			break
		if e.action=="fork" and ahead<85. and i+1<route.size():
			var pick := e.exits.find(route[i+1])
			aim = (float(pick)/(e.exits.size()-1)*2.-1.)*4.64
			break
	if road.height:
		controls.steer = 0.
		Pilot.perform(d)
		return
	if absf(aim)>11.:
		# Only add the climb bias on the bank itself. On a connector
		# shorter than 63 m it would aim beyond the approach guardrail.
		if road.wall==0:
			aim = signf(aim)*maxf(0.,road.width(s)-3.4)
		else:
			offset = signf(aim)*(4.5 if s<63. else .66)
	if road.length<9. and road.action=="fork":
		controls.steer = signf(aim)
		return
	Pilot.brake_for_bend(d,s,aim,wheel_speed)
	controls.steer = d.aim_at(road,s,aim+offset,.038)


func drive(n: int) -> bool:
	var w := course.switches[n]
	var route := plan(w)
	var info := "%s %d "%[Course.ALL_KEYS[course.track_id],n]
	if trace: print(info,route)
	if route.is_empty():
		print("No plan ",info)
		return false
	course.start_switches(false)
	props.traffic.reset()
	var d := Driver.new(course,0,1,true,false)
	# A long first jump can need a full tank before this circuit's first
	# ring. Carry the reward from a real opening lap to the second grid
	# crossing. Do not overwrite distances, gates, pickups or energy.
	var clock := 0.
	if not course.jumps.is_empty():
		for i in 20000:
			if i%4==0:
				Pilot.command(d,props,0,course.track_id==8)
				d.input.boost = false
			clock += DT
			d.step(DT,clock)
			props.collect(d,d.previous_distance)
			if d.road_id==course.last and d.distance>=course.length_m-39.: break
		if d.road_id!=course.last: return false
	var idx := 0
	var count := 0
	for tick in 46000:
		if tick%4==0: choose(d,route,idx)
		var prev := d.road_id
		clock+=DT
		d.step(DT,clock)
		props.collect(d,d.previous_distance)
		if trace and count!=d.wheels: print("  key ",d.road_id," ",d.race_time)
		count = d.wheels
		if trace and tick%8==0 and OS.get_cmdline_user_args().has("--steering"):
			var edge := d.road()
			print("T ",edge.id," %.2f lane %.3f h %.2f lat %.2f v %.2f str %.2f rate %.2f "%[edge.local_m(fposmod(d.distance,course.length_m)),d.lane,d.heading,d.lateral_speed,d.speed,d.steer,d.steering_rate]," nx ",roundi(d.nitro)," go ",d.input.boost," brake ",d.input.brake," gate ",int(edge.gate!=null)," high ",d.wall_access," next ",route[idx+1] if idx+1<route.size() else -1)
		if prev!=d.road_id:
			if trace: print("  Enter ",d.road_id," after ",prev," lap ",d.lap," lane %.2f yaw %.2f v %.2f lat %.2f "%[d.lane,d.heading,d.speed,d.lateral_speed]," rail ",d.rail_contacts," off ",d.missed_jumps," keys ",count)
			idx+=1
			if idx>=route.size() or d.road_id!=route[idx]:
				print("Diverted ",info,prev," at ",d.lane," got ",d.road_id," wanted ",route[idx] if idx<route.size() else -1," charge ",d.nitro," keys ",count)
				return false
		if idx==route.size()-1:
			if d.road().wall and not d.wall_access: continue
			if d.shortcuts<=0 or w.closed(d.race_time):
				print("Gate expired ",info)
				return false
			if trace: print("  open ",d.road_id," at ",d.race_time,"s lap ",d.lap,"  margin ",w.expiry-d.race_time)
			return true
		if d.finish>0.: break
	print("Timeout ",info)
	return false


func run() -> void:
	var args := OS.get_cmdline_user_args()
	for id in (Course.Tour.EXTRAS if "--tour" in args else range(Course.NAMES.size())):
		if args.has("--track") and id!=int(args[args.find("--track")+1]): continue
		course = Course.new(id)
		props = Objects.new()
		props.build(course,1)
		for j in course.switches.size():
			if args.has("--switch") and j!=int(args[args.find("--switch")+1]): continue
			if drive(j): done+=1
			else: failures+=1
		props.free()
		await process_frame
	print("ROUTES ",done," race paths opened, ",failures," failures")
	quit(failures)
