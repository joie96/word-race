extends SceneTree
## Sample every link, including shared arcs and parallel approaches, and
## consistently exercise the same 120 Hz stepping used in the exported game.
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Props = preload("res://race/objects.gd")
const Camera = preload("res://race/chase.gd")
const DT := 1.0 / 120.0
var checks := 0
var failures := 0


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.laps = 1
	run.call_deferred()


func expect(value: bool, note: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(note)


func geometry(course: Course) -> void:
	var prefix: String = Course.NAMES[course.id]
	for edge in course.roads:
		var frame := edge.sample(0.)
		var max_angle := 0.0
		var max_step := 0.0
		var narrowest := 100.
		var valid := true
		for i in range(1,ceili(edge.length)+1):
			var s := minf(i,edge.length)
			var next := edge.sample(s)
			valid = valid and next.is_finite() and absf(1.-next.basis.determinant())<.005
			max_step = maxf(max_step,next.origin.distance_to(frame.origin))
			max_angle = maxf(max_angle,next.basis.get_rotation_quaternion().angle_to(frame.basis.get_rotation_quaternion()))
			narrowest = minf(narrowest,edge.width(s))
			frame = next
		expect(valid,prefix+" frame orientation")
		expect(max_angle<.35 and max_step<2.8,prefix+" continuity")
		expect(narrowest>5.,prefix+" playable width")
		if edge.action=="fork":
			for j in edge.exits.size():
				var start := Driver.new(course,0,1,true,true)
				start.distance = edge.end-.03
				start.road_id = edge.id
				start.lane = (float(j)/(edge.exits.size()-1)*2.-1.)*4.4
				start.speed = 78.
				start.step(DT,1.)
				expect(start.road_id==edge.exits[j],prefix+" route selection")
		if edge.wall:
			var driver := Driver.new(course,0,4,true,true)
			driver.distance = edge.at(edge.length*.5)
			driver.road_id = edge.id
			driver.lane = edge.wall*(edge.width(edge.length*.5)+9.)
			driver.step(DT,1.)
			expect(driver.wall_ride and driver.pose().basis.y.dot(edge.sample(edge.length*.5).basis.y)<.38,prefix+" banking")
	expect(course.frame_at(0.).is_equal_approx(course.frame_at(course.length_m)),prefix+" lap seam")


func rings_and_pads(course: Course, props: Props) -> void:
	var d := Driver.new(course,0,0,true,true)
	var other := Driver.new(course,1,1,true,true)
	expect(props.locations.size()==100,"Rings per circuit")
	for i in props.locations.size():
		var p := props.locations[i]
		d.distance = p.x
		d.lane = p.y
		d.road_id = props.branches[i]
		props.collect(d,d.distance-.5)
		props.collect(d,d.distance-.5)
	expect(d.rings==100 and d.nitro==d.tank_capacity,"Each ring awards at most one charge")
	expect(other.rings==0 and props.rings.all(func(r): return r.layers==4 and r.visible),"Independent ring layers")
	other.distance = props.locations[0].x
	other.lane = props.locations[0].y
	other.road_id = props.branches[0]
	props.collect(other,other.distance-.5)
	expect(other.rings==1 and not props.rings[0].visible,"Ring hidden after both drivers")
	d = Driver.new(course,0,0,true,true)
	for pad in course.pads:
		d.distance = pad.x
		d.lane = pad.y
		d.road_id = int(pad.z)
		d.pad_time = 0.
		var count := d.pad_count
		d.step(DT,1.)
		var lifetime := d.burst_length
		if course.track_id==5 and int(pad.z)==21:
			lifetime += 2.60*pow(minf(1.,.88/d.mass),2.)
		expect(d.boosting and is_equal_approx(d.pad_time,lifetime) and d.pad_count==count+1,"Pad activation %s %s"%[course.id,pad])
		d.input.boost = true
		var charge := d.nitro
		d.step(DT,1.)
		expect(d.pad_time<lifetime and d.pad_count==count+1,"Single pad trigger")
		expect(d.nitro>=charge,"Automatic pad does not spend the driver's reserve")
		d.input.boost = false


func opponent(course: Course, level: int, props: Props, model: int, slot: int) -> float:
	Profile.difficulty = level
	var d := Driver.new(course,slot,model,false,true)
	for step in range(1,18001):
		var time := step*DT
		var before := d.distance
		d.think(DT,time,[d])
		d.step(DT,time)
		props.collect(d,before)
		if d.finish>0: break
	expect(d.finish>0 and d.lap==1,"Opponent %d car %d completes %s"%( [slot,model,Course.NAMES[course.id]] ))
	return d.finish


func driving(course: Course) -> void:
	var camera := Camera.new()
	root.add_child(camera)
	camera.setup(0)
	var d := Driver.new(course,0,3,true,true)
	d.input.gas = 1
	for i in 120: d.step(DT,(i+1)*DT)
	expect(d.speed>10. and d.distance>5.,"Acceleration")
	d.input.gas = 0
	d.input.brake = 1.
	for i in 120: d.step(DT,1+(i+1)*DT)
	expect(is_zero_approx(d.speed),"Brake to standstill")
	d.input.brake = 0
	d.lane = 7.
	d.input.recover_tap = true
	d.step(DT,2.)
	expect(is_zero_approx(d.lane) and d.reset_cooldown>0,"Reset to centre")
	d.input.recover_tap = false
	for i in 3:
		d.input.camera_tap = true
		camera.follow(d,DT)
		expect(camera.mode==(i+1)%3,"Camera sequence")
		d.input.camera_tap = false
		d.input.look_back = true
		camera.follow(d,DT)
		expect(camera.basis.z.dot(d.pose().basis.z)<-.95,"Rear camera")
		d.input.look_back = false
		camera.follow(d,DT)
		expect(camera.basis.z.dot(d.pose().basis.z)>.94,"Return to front")
	camera.queue_free()


func run() -> void:
	expect(ProjectSettings.get_setting("physics/common/physics_ticks_per_second")==120,"Simulation rate")
	for id in Course.NAMES.size():
		var course := Course.new(id)
		geometry(course)
		var props := Props.new()
		root.add_child(props)
		props.build(course,2)
		rings_and_pads(course,props)
		var results := []
		# Compare the three skill levels over the whole field, including the
		# different boost decisions, steering styles and fork approaches.
		for level in 3:
			var total := 0.
			for slot in range(1,6):
				total += opponent(course,level,props,(id*5+slot)%37,slot)
			results.append(total/5.)
		print(Course.NAMES[id]," AI average of 5 laps per level ",results)
		expect(results[0]>results[1] and results[1]>results[2],"Difficulty is ordered on "+Course.NAMES[id])
		driving(course)
		props.queue_free()
		await process_frame
	print(checks," limits checks, ",failures," failures")
	quit(failures)
