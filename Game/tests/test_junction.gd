extends SceneTree
## Paved turnouts, guarded branches and switchbacks between route coordinates.
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Race = preload("res://race/race.gd")
const Objects = preload("res://race/objects.gd")
const Ghost = preload("res://race/ghost.gd")
const DT := 1./120.
var checks := 0
var sweeps := 0
var returning := 0
var failures := 0
var transfers := 0
var blocked := 0
var maximum := 0.
var shared_catches := 0
var shared_hits := 0
var shared_drives := 0


func _initialize() -> void:
	Profile.testing = true
	Profile.loaded = true
	Profile.laps = 3
	run.call_deferred()


func expect(condition: bool,note: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		if failures<12: push_error(note)


var cam := preload("res://race/chase.gd").new()
var max_angle := 0.


func cross_link(course: Course,e: Course.Road,side: int) -> void:
	var other := course.roads[e.nearby[side]]
	var car := Driver.new(course,0,23,true,true)
	var direction := float(side)*2.-1.
	var name := "%s %d to %d "%[course.id,e.id,other.id]
	var principal := false
	var samples := 0
	for s in range(6,int(e.common[side])+10,2):
		var y := (e.side_width(s,direction)-1.87)*direction
		car.road_id = e.id
		car.lane = y
		car.cross_hold = 0.
		car.distance = e.at(s)
		car.station_offset = 0.
		car.speed = 67.
		car.steer = direction*.92
		car.lateral_speed = direction*11.
		car.heading = direction*.16
		car.race_time = 50.
		var base := car.pose()
		var nose := car.body_frame().basis.z
		cam.follow(car,DT,true)
		var view := cam.arm.z
		car._cross_deck(e,s)
		expect(car.message.is_empty(),name+"quiet lane change")
		if s>=e.common[side]: expect(car.road_id==e.id,name+"past the barrier")
		if car.road_id==e.id: continue
		cam.follow(car,DT)
		var turn := rad_to_deg(view.angle_to(cam.arm.z))
		max_angle = maxf(max_angle,turn)
		expect(turn<1.,name+"chase direction "+str(turn))
		transfers+=1
		samples+=1
		var offset := base.origin.distance_to(car.pose().origin)
		maximum = maxf(maximum,offset)
		expect(offset<.051 and nose.dot(car.body_frame().basis.z)>.992,name+"pose continuity")
		expect(absf(car.ranked_distance-e.at(s))<.001,name+"absolute score")
		expect(absf(car.lane)<other.side_width(other.local_m(car.distance),car.lane)-.249,name+"receiving lane")
		if not other.gate or principal: continue
		principal = true
		course.start_switches(false)
		car.cross_hold = 0.
		car.distance = e.at(s)
		car.road_id = e.id
		car.lane = y
		car.lateral_speed = direction*11.
		car.heading = direction*.16
		car.input.steer = direction*.77
		expect(car.support.crossing_factor(car,e,s,-direction)==1.,name+"locked gate retains steering support")
		car._cross_deck(e,s)
		blocked += 1
		expect(car.road_id==e.id,name+"shortcut remains locked")
		other.gate.expiry = 59.
		if s<e.common[side]-11.:
			expect(car.support.crossing_factor(car,e,s,-direction)==0.,name+"free to change lane")
			expect(car.support.crossing_factor(car,e,s,direction)==1.,name+"useful support retained")
		car._cross_deck(e,s)
		expect(car.road_id==other.id,name+"live switch opens the route")
		expect(car.message.is_empty(),name+"no shortcut banner")
		course.start_switches(true)
	if OS.get_cmdline_user_args().has("--trace"):
		print(name,"window ",e.common[side]," samples ",samples)


func late(course: Course,coming_from: int,crossing: float,level: int) -> void:
	var car := Driver.new(course,0,23,true,true)
	var edge := course.roads[coming_from]
	car.steering_help = level
	var direction := -1. if coming_from==3 else 1.
	var wanted := 4 if coming_from==3 else 3
	var name := "level %d from %d at %.1f "%[level,coming_from,crossing]
	var ghost := Ghost.new()
	car.road_id = 2
	car.distance = edge.start-.18
	car.lane = -direction*1.65
	car.speed = 72.
	car.input.gas = 1.
	var crossed := -1.
	var meter := 0.
	var i := 0
	var max_step := 0.
	while i<350 and car.distance<447.:
		var here := car.pose()
		var score := car.ranked_distance
		if car.distance>=crossing and crossed<0.:
			# Unwind before crossing the seam. The tyres still have momentum
			# and the test car is entering a narrow lane at 160 mph.
			# Stronger assists hold a much straighter line before the turn.
			# Aim across from that line instead of counting on early lateral drift.
			var bearing := .48 if level>=2 else .343
			car.input.steer = clampf((direction*bearing-car.heading)*5.35-car.steering_rate*.32,-1.,1.)
		elif crossed>0.: car.input.steer = car.aim_at(car.road(),car.road().local_m(car.distance),0.)
		car.step(DT,i*DT)
		if OS.get_cmdline_user_args().has("--sample") and crossing==376. and coming_from==3 and car.distance>413. and (i%2==0 or car.rail_contacts>0 and car.collision>.251):
			var other := course.roads[wanted]
			var relative := other.local_point(car.pose().origin,car.distance-edge.start)
			print("p ",car.rail_contacts,car._supported(car.road(),car.road().local_m(car.distance)),car.road_id," %.1f l%.2f to %.2f str%.2f h%.2f lat%.2f"%[car.distance,car.lane,relative.y,car.steer,car.heading,car.lateral_speed])
		if not i: expect(car.road_id==coming_from,name+"entered initial route")
		if crossed<0. and car.road_id==wanted: crossed = car.distance
		meter = maxf(meter,absf(car.ranked_distance-score))
		max_step = maxf(max_step,here.origin.distance_to(car.pose().origin))
		if i%8==0: ghost.update(i*DT,car)
		i+=1
	ghost.data = ghost.recording
	ghost.build_index(car)
	var steady := ghost.progress.size()>=10
	for n in range(1,ghost.progress.size()):
		var stride := ghost.progress[n]-ghost.progress[n-1]
		steady = steady and stride>0. and stride<9.
	print(name,"crossing %.2f step %.3f score %.3f rails %d"%[crossed,max_step,meter,car.rail_contacts])
	expect(crossed>=crossing and crossed<418. and car.road_id==wanted,name+"late steering")
	expect(steady,name+"ghost comparison")
	expect(max_step<.93 and meter<.96,name+"continuous movement")
	expect(not car.rail_contacts,name+"no invisible rail")


func contact(course: Course) -> void:
	Profile.track = 8
	var race := preload("res://race/race.tscn").instantiate() as Race
	root.add_child(race)
	current_scene = race
	race.set_physics_process(false)
	var first := Driver.new(course,0,23,true,true)
	var second := Driver.new(course,1,1,true,true)
	var original := race.drivers.duplicate()
	race.drivers.assign([first,second])
	first.road_id = 4
	second.road_id = 3
	first.distance = course.roads[4].at(34.)
	first.lane = 3.13
	var frame := first.pose()
	var ref := course.roads[3]
	var location := ref.local_point(frame.origin+frame.basis.x*1.92,34.)
	second.distance = ref.at(location.x)
	second.lane = location.y
	first.lateral_speed = 12.
	second.lateral_speed = -9.
	var span := first.pose().origin.distance_to(second.pose().origin)
	race._collide()
	expect(first.car_contacts==1 and second.car_contacts==1,"Two different paths touch side to side")
	expect(first.pose().origin.distance_to(second.pose().origin)>span,"Slide apart on common deck")
	first.lane = 0.
	second.lane = 0.
	var lane := first.lane
	race._collide()
	expect(first.lane==lane and second.lane==0.,"Separate world positions sharing the same lane")
	race.drivers.assign(original)



func sweep(course: Course,e: Course.Road,side: int) -> void:
	if e.common[side]<16.: return
	var direction := float(side)*2.-1.
	var name := "%s %d to %d "%[course.id,e.id,e.nearby[side]]
	var span := minf(e.length-5.,e.common[side]+6.)
	var jumps := 0
	var worst := 0.
	var incident := ""
	for start in range(2,int(e.common[side]),7):
		var car := Driver.new(course,0,(start+e.id)%37,true,true)
		car.road_id = e.id
		car.lane = -1.65*direction
		car.distance = e.at(start)
		car.speed = 84.
		car.input.gas = 1.
		car.input.steer = direction
		var i := 0
		while i<270 and car.road_id==e.id and car.distance<e.at(span):
			var pose := car.pose()
			var score := car.ranked_distance
			car.step(DT,i*DT)
			var distance := car.pose().origin.distance_to(pose.origin)
			var extra := distance-car.travel
			if extra>worst:
				worst = extra
				incident = "from %.1f at %.1f lane %.1f step %.3f rail %d"%[start,car.distance,car.lane,distance,car.rail_contacts]
			if extra>.41 and car.rail_contacts==0:
				if OS.get_cmdline_user_args().has("--trace"):
					print("Irregular ",name," s ",e.local_m(car.distance)," start ",start," lane ",car.lane," heading ",car.heading," velocity ",car.lateral_speed," move ",pose.basis.inverse()*(car.pose().origin-pose.origin)," common ",e.common)
				jumps+=1
			# Holding full lock after a rail impact can now turn the car around.
			# A change of deck coordinates must still leave the score continuous.
			# Inspect the actual displacement in the world as an independent
			# witness, including frames that also transfer to another branch.
			var progress:=car.ranked_distance-score
			if absf(progress-(car.distance-car.previous_distance))>.001:jumps+=1
			if progress<-.01:
				var retreat:=pose.basis.z.dot(car.pose().origin-pose.origin)
				# The step and its score are measured along the departure deck.
				# At a fork the same velocity can point backwards along one
				# branch and forwards along the other. Compare in one frame.
				var along := car.road_velocity()
				if car.road_id!=e.id:
					var velocity := car.pose().basis*Vector3(car.lateral_speed,0.,-along)
					along = -pose.basis.z.dot(velocity)
					expect(retreat>0. and along<0.,name+"reverse transfer in world space")
				if retreat<=0. or along>=0. or -progress/e.rate>distance+.02:
					jumps+=1
				else:returning+=1
			i+=1
		sweeps += 1
	if jumps or worst>.63:
		print("Border ",name," variation %.3f "%worst,incident," jumps ",jumps)
	expect(jumps==0,name+"no jump on open paving")


func encounters(course: Course) -> void:
	var props := Objects.new()
	props.build(course,2)
	for edge in course.roads:
		var pairs := 0
		for ref in edge.shared_rings:
			var idx := int(ref.z)
			var owner := course.roads[props.branches[idx]]
			var label := "%s %d #%d "%[course.KEYS[course.id],edge.id,idx]
			var car := Driver.new(course,0,23,true,true)
			car.road_id = edge.id
			car.previous_road = -1
			car.distance = edge.at(ref.x)
			car.lane = ref.y
			car.race_time = 8.
			expect(owner.id!=edge.id and edge.neighbours(owner.id),label+"sibling")
			course.start_switches(false)
			if edge.gate or owner.gate:
				# The high wall closes the fork beyond the shared road. A
				# ring in front of it belongs to both lanes, even at expiry.
				expect(edge.field_m<0. or ref.x<edge.field_m,label+"ring before glass")
				var probe := Driver.new(course,0,23,false,true)
				probe.road_id = edge.id
				probe.distance = car.distance
				probe.lane = car.lane
				probe.race_time = car.race_time
				props.collect(probe,probe.distance)
				expect(probe.collected[idx] and props.rings[idx].layers==6,label+"shared ring available to AI with closed gate")
				if edge.gate: edge.gate.expiry = 10.
				if owner.gate: owner.gate.expiry = 10.
			car.lane = ref.y+3.09*(-1. if ref.y>0. else 1.)
			props.collect(car,car.distance)
			expect(not car.collected[idx],label+"wrong lane")
			car.lane = ref.y
			var old := car.rings
			props.collect(car,car.distance)
			expect(car.collected[idx] and car.rings==old+1,label+"catch")
			expect(props.rings[idx].layers==4 and props.rings[idx].visible,label+"remaining split camera")
			car.road_id = owner.id
			car.distance = props.locations[idx].x
			car.lane = props.locations[idx].y
			props.collect(car,car.distance)
			expect(car.rings==old+1,label+"no duplicate after changing lanes")
			var opponent := Driver.new(course,1,1,true,true)
			opponent.road_id = owner.id
			opponent.distance = car.distance
			opponent.lane = car.lane
			props.collect(opponent,opponent.distance)
			expect(opponent.collected[idx] and not props.rings[idx].visible,label+"second player")
			shared_catches += 1
			pairs += 1
		for ref in edge.shared_markers:
			var idx := int(ref.z)
			var piece := props.traffic.pieces[idx]
			var owner := course.roads[int(piece.location.z)]
			var car := Driver.new(course,0,23,true,true)
			car.road_id = edge.id
			car.distance = edge.at(ref.x)
			car.lane = ref.y
			car.race_time = 8.
			car.speed = 76.
			var label := "%s %d obstacle %d "%[course.KEYS[course.id],edge.id,idx]
			expect(edge.neighbours(owner.id) and owner.id!=edge.id,label+"sibling")
			props.traffic.reset()
			course.start_switches(false)
			if edge.gate or owner.gate:
				props.traffic.contact(car)
				expect((edge.field_m<0. or ref.x<edge.field_m) and piece.age==0.,label+"physical obstacle before glass")
				props.traffic.reset()
			course.start_switches(true)
			car.lane = ref.y+4.18*(-1. if ref.y>0. else 1.)
			props.traffic.contact(car)
			expect(piece.age<0.,label+"near miss")
			car.lane = ref.y
			props.traffic.contact(car)
			expect(piece.age==0. and not piece.stamp.visible,label+"direct collision")
			var h := car.knocked
			props.traffic.contact(car)
			expect(car.knocked==h and props.traffic.moving.count(piece)==1,label+"single impulse")
			if absf(ref.y)<edge.side_width(ref.x,ref.y)-1.12:
				# Drive a car down the adjacent lane at racing speed, without
				# switching the road id. Contact must precede the axle centre.
				props.traffic.reset()
				car.lane = ref.y
				car.distance = edge.at(ref.x-4.1)
				car.speed = 76.
				car.input.gas = 1.
				car.input.steer = 0.
				car.cross_hold = .24
				for step in 10:
					car.step(DT,8.+step*DT)
					props.traffic.contact(car)
					if piece.age>=0.: break
				expect(car.road_id==edge.id and piece.age>=0. and car.distance<edge.at(ref.x),label+"approach")
				shared_drives += 1
			shared_hits += 1
			pairs += 1
		if pairs>0: course.start_switches(true)
	props.free()


func run() -> void:
	root.add_child(cam)
	for venue in Course.Tour.ACTIVE:
		var course := Course.new(venue)
		course.start_switches(true)
		for e in course.roads:
			for side in 2:
				if e.nearby[side]>=0:
					cross_link(course,e,side)
					sweep(course,e,side)
		if venue==8:
			for lane in [3,4]:
				for at in [358.,364.,370.,376.]:
					for level in range(1,4): late(course,lane,at,level)
			contact(course)
		encounters(course)
	expect(shared_catches>=12 and shared_hits>=111 and shared_drives>=14,"Overlapping object coverage")
	print("Shared markers ",shared_hits,", drives ",shared_drives,", rings ",shared_catches)
	expect(transfers>100 and blocked>=12,"Test coverage")
	print("Verified wrong-way steps on shared decks ",returning)
	print("Transfers ",transfers,", runs ",sweeps,", locked ",blocked,", max change (m) ",maximum)
	print("Max camera turn on a common surface ",max_angle)
	cam.free()
	print("Junction ",checks," checks, ",failures," failures")
	Profile.close_game(self,int(failures>0))
