extends SceneTree
## Collect all 1,500 rings through normal steering, pedal and route inputs.
## Each attempt starts at the start line. The pilot neither inserts vehicles
## near rings nor edits road_id, lane, distance, speed or the collection mask.
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Props = preload("res://race/objects.gd")
const Profile = preload("res://core/profile.gd")
const Pilot = preload("res://tests/pilot.gd")
const DT := 1./120.
var course: Course
var taken := PackedByteArray()
var on_link: Array[PackedInt32Array] = []
var value := PackedInt32Array()
var chosen := PackedInt32Array()
var lap := 0
var count := 0
var target := -1
var debug := false
var driven := 0


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.laps = 2
	Profile.mode = Profile.TRIAL
	Profile.steering[0] = 1
	run.call_deferred()


# Maximum number of unclaimed rings from this edge to the finish. Recompute
# between attempts, so that duplicate approaches cannot lock the planner out.
func evaluate(link: int) -> int:
	if value[link]>=0: return value[link]
	var edge := course.roads[link]
	var score := 0
	for k in on_link[link]:
		if not taken[k]: score+=1
	var best := -1
	var follow := edge.exits[edge.preferred]
	for j in edge.exits:
		var rest := evaluate(j) if j!=course.first else 0
		if rest>best or (rest==best and (j==edge.exits[edge.preferred])):
			best = rest
			follow = j
	value[link] = score+best
	chosen[link] = follow
	return value[link]


func ahead(driver: Driver, r: Course.Road, s: float) -> Vector2:
	var delta := 0.
	var lookahead := 183. if lap>=4 else 128.
	target = -1
	for step in 7:
		for i in on_link[r.id]:
			var ring := course.rings[i]
			if taken[i] or driver.collected[i]: continue
			# Floor and wall pickups sometimes share progress on the same road.
			if r.wall and lap%2==0 and absf(ring.y)<10.: continue
			if r.wall and lap%2==1 and absf(ring.y)>10.: continue
			var distance := delta+r.local_m(ring.x)-s
			if distance< -2.: continue
			if distance>lookahead: return Vector2(INF,0.)
			target = i
			return Vector2(distance,ring.y)
		delta+=r.length-s
		s=0.
		if delta>lookahead or r.id==course.last: break
		r = course.roads[chosen[r.id]]
	return Vector2(INF,0.)


func command(d: Driver) -> void:
	var road := d.road()
	var s := road.local_m(fposmod(d.distance,course.length_m))
	var left := road.length-s
	var aim := ahead(d,road,s)
	var goal := aim.y
	var controls := d.input
	controls.brake = 0.
	controls.drift = false
	controls.gas = 1.
	controls.boost = false
	controls.roll = 0
	controls.flip = 0
	controls.camera_tap = false
	if d.flight>=0. or road.height:
		controls.steer = 0.
		Pilot.perform(d)
		if d.jump.active:
			# Some rows begin on the first metre of the low deck.
			# Select the lower arc for those rings even during a trick.
			if chosen[d.jump.high.entries[0]]==d.jump.low.id: controls.boost = false
			elif d.jump.thrust<1.08 and d.flight<.53: controls.boost = true
		return
	var fork := road
	var until := left
	while until<83. and fork.action=="":
		fork = course.roads[chosen[fork.id]]
		until += fork.length
	if fork.action=="fork" and until<83.:
		var index := fork.exits.find(chosen[fork.id])
		if aim.x>until or until<15.:
			goal = (float(index)/(fork.exits.size()-1)*2.-1.)*4.76
			if fork.preferred==index and aim.x>until and aim.x<until+25. and absf(aim.y)<1.:
				goal = 0.
	if road.action=="fork" and road.exits.size()==2 and left<16. and chosen[road.id]==road.exits[road.preferred]:
		goal*=.47
	if road.on_ramp(s)>.001 or (road.action=="ramp" and left<49.):
		var lip := road
		while lip.action!="ramp" and lip.exits.size()==1: lip=course.roads[lip.exits[0]]
		controls.boost = course.roads[chosen[lip.id]].height>0.
		# Choose the low trajectory by easing off above approach speed.
		# Holding the brake at walking pace would engage reverse.
		if not controls.boost and d.speed>47.:
			controls.brake = clampf((d.speed-50.)*.15,0.,1.)
			controls.gas = 0.
	if lap>=4 and road.action=="ramp" and left<87.:
		# A ring on the first car lengths after landing requires a
		# lateral offset on approach. No lateral control in mid-air.
		var arc := course.roads[chosen[road.id]]
		var deck := course.roads[arc.exits[0]]
		for k in on_link[deck.id]:
			var ring := course.rings[k]
			if taken[k] or d.collected[k] or deck.local_m(ring.x)>32.: continue
			goal = clampf(ring.y,-5.7,5.7)
			break
	var border := road.width(s)-1.51
	var wall := absf(goal)>11.
	var follow := goal
	if wall:
		var side := signf(goal)
		var offset := goal*side
		# Enter the lower row late with rolling wheels. A long slide up
		# the approach rail costs speed and holding the handbrake at low
		# speed can keep the car parked on the approach.
		var lead := 35. if lap>=4 and offset>16. else 24.
		if lap>=6: lead=4.
		if road.wall!=int(side) and left>lead:
			follow = minf(7.84,border-.54)*side
		else:
			var early := road.wall!=int(side) or s<32.
			follow = side*(offset+1.23)
			if early or s<70.: follow = side*minf(28.61,offset+7.13)
			if lap>=4 and road.wall==int(side):
				follow=side*(offset+.89)
				if s<34. and offset>16.: follow=side*(offset+6.78)
		# Retry a missed lower row by entering the bank more gently.
		if lap>=6 and offset<25.5 and road.wall==int(side):
			follow=side*(offset-.25-.18*maxf(0.,d.lateral_speed*side))
		if lap>=2 and aim.x<95. and ((road.wall==0 and left<78.) or (road.wall!=0 and s<31.)):
			controls.gas = 1. if d.speed<56. else 0.
			controls.brake = .84 if d.speed>59. else 0.
	if not wall:
		var pace := 150.
		if lap>=3 and aim.x<115.: pace = maxf(36.,61.-3.5*lap)
		Pilot.brake_for_bend(d,s,follow,pace)
	controls.steer = d.aim_at(road,s,follow,.036)
	if debug and lap==4 and d.lap==2 and OS.get_cmdline_user_args().has("--steering"):
		print("T ",road.id," %.2f lane %.3f h %.2f lat %.2f v %.2f aim %.2f cmd %.2f rate %.2f turn %.2f "%[s,d.lane,d.heading,d.lateral_speed,d.speed,follow,controls.steer,d.steering_rate,road.lift(s)]," tilt ",snappedf(road.sample(s,d.lane).basis.x.y,.01)," target ",target," next ",chosen[road.id])
	if debug and aim.x<4. and aim.x>=0.:
		print(" lap ",lap," road ",road.id," s %.1f"%s," pace %.1f hd %.2f lateral %.1f impact %.1f lane %.2f"%[d.speed,d.heading,d.lateral_speed,d.collision,d.lane]," -> ",target," %.2f"%goal)


func attempt(props: Props) -> int:
	props.traffic.reset()
	value.fill(-1)
	evaluate(course.first)
	var driver := Driver.new(course,0,1,true,false)
	var before := count
	for tick in 24000*Profile.laps:
		if tick%4==0: command(driver)
		var prev := driver.road_id
		driver.step(DT,(tick+1)*DT)
		if debug and prev!=driver.road_id and driver.road_id!=chosen[prev]: print("diverted: ",prev," expected ",chosen[prev]," actual ",driver.road_id," speed ",driver.speed," lane ", driver.lane)
		if debug and prev!=driver.road_id and on_link[driver.road_id].size()>0:
			print("start ",lap," lap ",driver.lap," entering ",driver.road_id," via ",prev," speed ",roundi(driver.speed)," lane ",snappedf(driver.lane,.1)," lat ",snappedf(driver.lateral_speed,.1)," yaw ",snappedf(driver.heading,.01)," nitro ",roundi(driver.nitro)," contact ",driver.rail_contacts," misses ",driver.missed_jumps)
		props.collect(driver,driver.previous_distance)
		if driver.finish>0.: break
	if driver.finish<=0.: push_error("Could not finish in "+course.NAMES[course.id])
	else: driven+=Profile.laps
	for i in driver.collected.size():
		if driver.collected[i] and not taken[i]:
			taken[i]=1
			count+=1
	return count-before


func run() -> void:
	var total := 0
	var needed := 0
	var attempts := 0
	var args := OS.get_cmdline_user_args()
	debug = args.has("--trace")
	for id in Course.NAMES.size():
		if args.has("--track") and id!=int(args[args.find("--track")+1]): continue
		Profile.track = id
		course = Course.new(id)
		var layout := Props.new()
		layout.build(course,1)
		taken.resize(100)
		taken.fill(0)
		count = 0
		on_link.clear()
		value.resize(course.roads.size())
		chosen.resize(course.roads.size())
		for r in course.roads: on_link.append(PackedInt32Array())
		for i in course.rings.size(): on_link[int(course.rings[i].z)].append(i)
		var results := []
		for i in 12:
			lap = i
			var got := attempt(layout)
			attempts += 1
			results.append(got)
			if count==100 or (got==0 and i>6 and results[i-1]==0): break
		var missed := []
		for i in taken.size():
			if taken[i]: continue
			var pos := course.rings[i]
			missed.append("%d=%d@%.1f/%.1f"%[i,int(pos.z),course.roads[int(pos.z)].local_m(pos.x),pos.y])
		total+=count
		needed+=100
		print(id," ",course.NAMES[id]," ",count," ",results," ",missed)
		layout.free()
		await process_frame
	print("COLLECTION ",total," / ",needed," rings in ",attempts," starts, ",driven," complete laps")
	var failures := int(total!=needed or driven!=attempts*Profile.laps)
	print("Complete podium collection, ",failures," failures")
	quit(failures)
