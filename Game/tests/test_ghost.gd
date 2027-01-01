extends SceneTree
## Time-trial replay must preserve full three-dimensional rotation, including
## the first compressed tyre after landing. Also read the original file format.
const Ghost = preload("res://race/ghost.gd")
const Driver = preload("res://race/driver.gd")
const Course = preload("res://race/course.gd")
const Profile = preload("res://core/profile.gd")
const DT := 1./120.
var fails := 0
var checks := 0
var scene := Node3D.new()


func expect(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		fails += 1
		if fails<8: push_error(label)


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = false
	Profile.storage = ProjectSettings.globalize_path("user://qa-ghost-%d"%OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Profile.storage)
	run.call_deferred()


func write_trace(car: Driver,fall: bool) -> Array[Transform3D]:
	var ghost := Ghost.new()
	ghost.setup(scene,car)
	var samples: Array[Transform3D] = []
	car.road_id = 0
	car.distance = car.road().at(car.road().length-10.)
	car.speed = 78.
	car.input.gas = 1.
	car.input.boost = true
	car.nitro = car.tank_capacity
	car.steering_help = 0
	if fall:
		car.heading = .263
		car.lateral_speed = 16.
	var saw_fall := false
	var upside_down := false
	for j in 432:
		var t := car.flight*car.air_time
		car.input.roll = .67 if t>.07 and t<1.38 else 0.
		car.input.flip = .56 if t>.07 and t<1.38 else 0.
		car.input.steer = 0.
		car.step(DT,(j+1)*DT)
		if car.body_frame().basis.y.y<-.55: upside_down=true
		if car.missed_time>0.: saw_fall=true
		if j%8==0: samples.append(car.body_frame())
		ghost.update(j*DT,car)
	expect(ghost.recording.size()==samples.size()*Ghost.WIDTH,"record at 15 Hz")
	expect(upside_down and car.air_count==1 and saw_fall==fall,"flight path with roll and pitch")
	ghost.save(car.model)
	return samples


func verify(car: Driver,poses: Array[Transform3D],fall: bool) -> void:
	var ghost := Ghost.new()
	ghost.setup(scene,car)
	expect(ghost.rig!=null and ghost.data.size()==poses.size()*Ghost.WIDTH,"load ghost")
	if not ghost.rig: return
	var cuts := 0
	for n in poses.size()-1:
		var before := poses[n]
		var after := poses[n+1]
		var direct := ghost.pose_at(n*ghost.stride)
		expect(direct.origin.distance_to(before.origin)<.001 and direct.basis.y.dot(before.basis.y)>.99999 and direct.basis.z.dot(before.basis.z)>.99999,"3D pose sample %d"%n)
		ghost.update((n+.25)*Ghost.STEP,car)
		var expected := before.interpolate_with(after,.25)
		if before.origin.distance_to(after.origin)>14.:
			expected=before
			cuts+=1
		var actual := ghost.rig.transform
		expect(actual.origin.distance_to(expected.origin)<.001 and actual.basis.y.dot(expected.basis.y)>.99999,"quarter tick %d"%n)
	expect(cuts==int(fall),"cut only at respawn")


func fixture(car: Driver,bytes: PackedByteArray,model: int) -> Ghost:
	var ghost := Ghost.new()
	var name := Profile.ghost_name(car.course.track_id)
	var stream := FileAccess.open(name,FileAccess.WRITE)
	stream.store_32(model)
	stream.store_buffer(bytes)
	stream.close()
	ghost.setup(scene,car)
	return ghost


# Record all courses before opening the first one again. Two races which
# share a sky, soundtrack or base landscape must never share ghost files.
func tour_trials() -> void:
	Profile.mode=Profile.TRIAL
	var paths := {}
	var traces := {}
	for id in Course.Tour.ACTIVE:
		Profile.track=id
		var course := Course.new(id)
		var car := Driver.new(course,0,1,true,true)
		var writer := Ghost.new()
		writer.setup(scene,car)
		expect(not paths.has(writer.file),"unique time trial path %d"%id)
		paths[writer.file]=id
		expect(writer.file.ends_with("ghost-%s-%d.bin"%[Profile.VERSION,id]),"isolated build")
		expect(Profile.record_group(id)=="track_%d"%id,"distinct course records")
		car.road_id=course.main[0].id
		for i in 3:
			car.distance=20.+id*.41+4.*i
			car.lane=(id%5-2)*.75
			writer.update(i*Ghost.STEP,car)
		expect(writer.recording.size()==Ghost.WIDTH*3,"new trace %d"%id)
		traces[id]=writer.recording
		writer.save(car.model)
		expect(Profile.record("trial",200.+id) and not Profile.record("trial",210.+id),"time record %d"%id)
		expect(Profile.record("rings",1.+id,true) and not Profile.record("rings",float(id),true),"ring record %d"%id)
	for id in Course.Tour.ACTIVE:
		Profile.track=id
		var car := Driver.new(Course.new(id),0,1,true,true)
		var reader := Ghost.new()
		reader.setup(scene,car)
		expect(reader.rig and reader.data==traces[id],"correct ghost %d"%id)
		expect(Profile.best("trial",id)==200.+id and Profile.best("rings",id)==1.+id,"independent records %d"%id)
		if reader.rig:
			reader.update(.5*Ghost.STEP,car)
			expect(reader.rig.transform.is_finite() and is_equal_approx(reader.state.distance,22.+id*.41),"replayed start %d"%id)
			reader.rig.queue_free()
			await process_frame
	print("Trials ",paths.size()," separate files")


func wrong_grid(course:Course) -> void:
	var car:=Driver.new(course,0,1,true,true)
	var writer:=Ghost.new()
	writer.file=Profile.ghost_name(course.track_id)
	# Roll through the line against traffic, turn and come back, then
	# back up in R. The timing index waits for a new personal best station.
	var travel:=[5.,3.,1.,-1.,-3.,-5.,-5.,-3.,-1.,1.,3.,5.,7.,6.,5.]
	for i in travel.size():
		car.distance=travel[i]
		car.road_id=course.last if car.distance<0. else course.first
		car.heading=PI if i<6 else 0.
		writer.update(i*Ghost.STEP,car)
	writer.save(car.model)
	var copy:=Ghost.new()
	copy.setup(scene,car)
	expect(copy.rig!=null and copy.progress.size()==travel.size(),"load signed grid trace")
	if not copy.rig:return
	for i in range(1,travel.size()):
		expect(copy.progress[i]==(5. if i<12 else 7.),"timing index across grid "+str(i))
		var roll:=copy.wheel_path[i]-copy.wheel_path[i-1]
		if i<6 or (i>6 and i<13):expect(roll>0.,"wheels run forward in D "+str(i))
		if i>12:expect(roll<0.,"wheels back up in R")
	copy.update(3.5*Ghost.STEP,car)
	expect(absf(copy.state.distance+2.)<.001 and copy.state.road_id==course.last and copy.rig.transform.is_finite(),"signed playback before lap one")
	copy.compare_at(6.,13.*Ghost.STEP)
	expect(absf(copy.comparison-1.5*Ghost.STEP)<.001,"first passage time after return")
	var broken:=writer.recording.duplicate()
	broken[0]=-course.length_m*8.
	expect(not fixture(car,broken.to_byte_array(),Ghost.POSE_FORMAT+car.model).rig,"reject implausible negative stations")
	copy.rig.queue_free()


func run() -> void:
	root.add_child(scene)
	if "--tour" in OS.get_cmdline_user_args(): await tour_trials()
	Profile.track=0
	var c := Course.new()
	for fall in [false,true]:
		var car := Driver.new(c,0,1,true,true)
		var samples := write_trace(car,fall)
		verify(car,samples,fall)
	wrong_grid(c)
	var legacy := Driver.new(c,0,1,true,true)
	var arc := c.jumps[0]
	var old := PackedFloat32Array([10.,.15,-.25,0.,0.,0.,14.,.18,-.21,0.,0.,0.,arc.at(5.),1.,.04,float(arc.id),1.6,-2.,arc.at(10.),1.,.08,float(arc.id),1.4,-2.])
	var first := fixture(legacy,old.to_byte_array(),1)
	expect(first.rig!=null and first.stride==6,"read legacy ghost")
	if first.rig:
		first.update(.5*Ghost.STEP,legacy)
		expect(absf(first.state.distance-12.)<.01 and first.rig.transform.is_finite(),"legacy interpolation")
		first.update(2.5*Ghost.STEP,legacy)
		expect(first.state.flight>0. and first.rig.transform.is_finite(),"legacy jump")
	expect(not fixture(legacy,old.to_byte_array(),36).rig,"hide ghost until its car is licensed")
	expect(not fixture(legacy,old.to_byte_array(),999).rig,"reject invalid model")
	old[3]=999.
	expect(not fixture(legacy,old.to_byte_array(),1).rig,"reject invalid road")
	var invalid := PackedFloat32Array()
	invalid.resize(Ghost.WIDTH*2)
	expect(not fixture(legacy,invalid.to_byte_array(),Ghost.POSE_FORMAT+1).rig,"reject non-unit rotation")
	scene.queue_free()
	await process_frame
	print("Ghost ",checks," checks, ",fails," failures")
	quit(1 if fails else 0)
