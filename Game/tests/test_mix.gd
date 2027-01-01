extends SceneTree
## --mix also exercises the imported tracks on the dummy audio server.
const Driver = preload("res://race/driver.gd")
const Course = preload("res://race/course.gd")
const Profile = preload("res://core/profile.gd")
const Vehicle = preload("res://race/vehicle.gd")
const Gearbox = preload("res://core/gearbox.gd")
const Sound = preload("res://core/sound.gd")
var failures := 0
var checks := 0
var active_voices: Array[WeakRef] = []


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	run.call_deferred()


func expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)


func transaxle(course: Course,m: int,frequency: int) -> void:
	var box := Gearbox.new(m)
	var d := Driver.new(course,0,m,true,true)
	var dt := 1./frequency
	var up := 0
	var down := 0
	var valid := true
	var smooth := true
	var unloaded := 0.
	var step_size := 0.
	var early_cut := 0.
	var closings := 0
	var approach := 0.
	var recede := 2.
	var label := "%s %d "%[Vehicle.NAMES[m],frequency]
	d.input.gas = 1.
	for tick in (frequency*15):
		var time := tick*dt
		d.speed = minf(110.,13.*time)
		if time>10.:
			d.input.gas = 0.
			d.speed = maxf(0.,110.-(time-10.)*31.)
		var rate := box.engine_rate()
		box.step(d,dt)
		step_size = maxf(step_size,absf(log(box.engine_rate()/rate)/log(2.))/dt)
		unloaded = maxf(unloaded,box.unloading_db())
		if not box.clutch and box.unloading_db()!=0.: smooth = false
		if box.changed:
			early_cut = maxf(early_cut,box.unloading_db())
			if box.cut>0.: up+=1
			else: down+=1
		if not box.pitch>.198 or not box.pitch<2.33 or box.gear<0 or box.gear>5: valid=false
		var distance := Vector2(3.2,(time-1.6)*39.).length()
		var doppler := box.pass_by(dt,distance)
		approach = maxf(approach,doppler)
		recede = minf(recede,doppler)
		if box.passing: closings+=1
	expect(up==5 and down==5,label+"shifts "+str(Vector2i(up,down)))
	expect(valid and absf(box.pitch-box.idle)<.013,label+"speed")
	expect(smooth and early_cut==0. and unloaded>1.2 and unloaded<=1.721,label+"rounded clutch contour")
	expect(step_size<5.24 and absf(box.audible_rpm()-box.idle)<.013,label+"continuous pitch (octaves per second %.3f)"%step_size)
	expect(approach>1.09 and recede<.93 and closings==1,label+"pass-by")
	d.flight = .34
	d.drift = true
	d.slide = 1.
	d.speed = 74.
	for tick in frequency: box.step(d,dt)
	expect(box.voltage>.95 and box.skid==0. and not box.changed and box.gear==0,label+"in flight")
	d.flight = -1.
	for tick in frequency: box.step(d,dt)
	expect(box.voltage==0. and box.skid>.6 and box.gear>=4,label+"skid")


func mixer(course: Course) -> void:
	var sound := Sound.new()
	root.add_child(sound)
	Profile.players = course.id%4+1
	var before := AudioServer.bus_count
	var field := []
	for i in 6:
		var model := (course.id*6+i)%Vehicle.NAMES.size()
		var d := Driver.new(course,i,model,i<Profile.players,false)
		d.rig = Vehicle.new()
		root.add_child(d.rig)
		d.rig.build(model,-1,false)
		d.rig.position = Vector3(i*4.5,0,0)
		d.input.gas = 1.
		d.speed = 71.
		field.append(d)
	sound.start(course.id,field,PackedVector3Array([Vector3.ZERO]))
	expect(sound.motors.size()==Profile.players and sound.rivals.size()==field.size()-Profile.players,"local channels")
	expect(AudioServer.bus_count==before+3+Profile.players*2+sound.rivals.size(),"scoped output, vehicle and directional buses")
	expect(sound.impact_sides.size()==(2 if Profile.players==1 else 0),"Directional sends only on one screen")
	for i in Profile.players:
		sound.play("ring",i)
		expect(sound.effects[sound.fx_index-1].bus==sound.signal_channels[i],"Dry pickup panning")
		if Profile.players>1:
			var seat := AudioServer.get_bus_effect(AudioServer.get_bus_index(sound.channels[i]),0) as AudioEffectPanner
			var cue := AudioServer.get_bus_effect(AudioServer.get_bus_index(sound.signal_channels[i]),0) as AudioEffectPanner
			expect(seat!=null and cue!=null and is_equal_approx(seat.pan,cue.pan),"Engine and cue on matching sides")
	expect(sound.habitat.stream.get_length()>=29.9 and sound.landmark.stream.get_length()>=18.9,"habitat and landmark layers")
	for source in sound.motors:
		var pair := source.stream as AudioStreamSynchronized
		expect(pair.stream_count==2 and is_equal_approx(pair.get_length(),4.),"Shared engine clock")
		for index in 2:
			var pcm := pair.get_sync_stream(index) as AudioStreamWAV
			expect(pcm.loop_begin==0 and pcm.loop_end==176400 and pcm.loop_mode==AudioStreamWAV.LOOP_FORWARD,"Locked exhaust loop")
		if source!=sound.motors[0]:
			expect(source.stream!=sound.motors[0].stream,"Independent load in split screen")
	for source in sound.intakes+sound.idles:
		expect(source.stream.get_length()>2.99 and source.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"loop")
	for i in 61: sound.drive(field,1./120.)
	expect(sound.wetness>=.70 and sound.acoustics.wet>=.21,"under cover")
	for d in field:
		d.rig.position += Vector3(180,0,0)
		d.flight = .34
	for i in 60: sound.drive(field,1./120.)
	expect(sound.wetness<.01 and sound.road.volume_db< -70. and sound.voltage.volume_db> -32.,"flying clear")
	for key in Sound.TRIM: sound.play(key)
	sound.pause(true)
	expect(sound.motors[0].stream_paused and sound.habitat.stream_paused,"pause")
	sound.play("back")
	var cue := sound.navigation[sound.nav_index-1]
	expect(cue.playing and not cue.stream_paused and cue.bus==sound.output and cue.stream==sound.sample("back"),"Pause menu can be heard")
	expect(sound.motors[0].stream_paused and sound.habitat.stream_paused,"UI does not wake the engine")
	sound.pause(false)
	expect(not sound.motors[0].stream_paused and not sound.habitat.stream_paused,"resume")
	sound.play("finish")
	sound.pause(true,false)
	expect(sound.motors[0].stream_paused and not sound.effects[(sound.fx_index-1)%sound.effects.size()].stream_paused,"finish cue continues")
	sound.pause(false)
	# The dummy backend mixes on its own thread. Keep weak references so
	# we can verify that the final callbacks actually retire after free().
	for source in sound.get_children():
		if (source is AudioStreamPlayer or source is AudioStreamPlayer3D) and source.playing:
			active_voices.append(weakref(source.get_stream_playback()))
	sound.free()
	for d in field: d.rig.free()
	expect(AudioServer.bus_count==before,"no bus leak")
	await process_frame


func traffic(course: Course) -> void:
	const DT := 1./120.
	var before := AudioServer.bus_count
	var saved := int(Profile.settings.vertical)
	var field := []
	var views := []
	for i in 6:
		var d := Driver.new(course,i,0,i==0,false)
		d.rig = Vehicle.new()
		root.add_child(d.rig)
		d.rig.build(0,-1,false)
		d.rig.position = Vector3(i*120.,0.,0.)
		d.input.gas = 1.
		d.speed = 64.
		field.append(d)
		if i<4:
			var view := Camera3D.new()
			root.add_child(view)
			views.append(view)
	for count in [1,2,3,4]:
		Profile.players = count
		Profile.settings.vertical = 1
		for i in field.size():
			field[i].human = i<count
			field[i].rig.position = Vector3(i*120.,0.,0.)
		var sound := Sound.new()
		root.add_child(sound)
		sound.start(0,field)
		var rival := sound.rivals[0]
		var car: Driver = field[count]
		expect(sound.rivals.size()==6-count and sound.motors.size()==count,"Each engine exists once")
		var ear: int = count-1
		var point: Vector3 = field[ear].rig.position
		car.rig.position = point+Vector3.RIGHT*4.3
		for k in 150: sound.drive(field,DT,views)
		var near := rival.motor.volume_db
		var offset: float = sound.motors[ear].volume_db-near
		expect(rival.listener==ear and offset>4. and offset<7.,"Adjacent engine audible for every seat")
		expect(rival.pan.pan>.2 and rival.motor.playing and rival.idle.playing,"Right side "+str(count))
		var direction := rival.pan.pan
		views[ear].position = point+Vector3(0.,8.,35.)
		for k in 48: sound.drive(field,DT,views)
		expect(absf(rival.motor.volume_db-near)<.4 and absf(rival.pan.pan-direction)<.025,"Camera offset leaves sound in place")
		views[ear].rotation.y = PI
		for k in 30: sound.drive(field,DT,views)
		expect(rival.pan.pan<direction-.38,"Rear camera reverses lateral bearing")
		views[ear].rotation.y = 0.
		car.rig.position = point+Vector3.FORWARD*35.
		for k in 76: sound.drive(field,DT,views)
		expect(rival.motor.volume_db<near-11. and rival.motor.volume_db>near-19.,"Falloff on the straight")
		car.rig.position = point+Vector3.FORWARD*90.
		for k in 16: sound.drive(field,DT,views)
		expect(rival.motor.volume_db==Sound.QUIET and rival.listener<0 and not rival.wake.playing,"Far car retires")
		var wakes := 0
		for k in 250:
			car.rig.position = point+Vector3(-4.,0.,28.-k*DT*31.)
			sound.drive(field,DT,views)
			if sound.gearboxes[count].passing: wakes += 1
		expect(wakes==1,"Exactly one passing sound")
		for i in range(count,field.size()):
			field[i].rig.position = point+Vector3(-3.5,0.,4.*(i-count))
		for k in 115: sound.drive(field,DT,views)
		expect(sound.group_trim<-.65 and sound.group_trim> -6.5,"Crowded grid leaves room for local engine")
		sound.pause(true)
		expect(rival.motor.stream_paused and rival.idle.stream_paused,"Traffic respects pause")
		sound.pause(false)
		car.rig.visible = false
		sound.drive(field,DT,views)
		expect(rival.motor.volume_db==Sound.QUIET and rival.idle.volume_db==Sound.QUIET and not rival.wake.playing,"Hidden car silent")
		car.rig.visible = true
		sound.free()
		Profile.settings.vehicle_sound = 0
		sound = Sound.new()
		root.add_child(sound)
		sound.start(0,field)
		sound.drive(field,DT,views)
		expect(sound.rivals.is_empty() and not sound.motors[0].playing,"Muted vehicle group creates no rival voices")
		Profile.settings.vehicle_sound = 8
		sound.free()
		expect(AudioServer.bus_count==before,"Traffic sends retired")
	for d in field: d.rig.free()
	for view in views: view.free()
	Profile.settings.vertical = saved
	Profile.players = 1


func run() -> void:
	var course := Course.new(0)
	for m in Vehicle.NAMES.size():
		for frequency in [60,120,240]: transaxle(course,m,frequency)
	if OS.get_cmdline_user_args().has("--mix"):
		traffic(course)
		for i in Course.NAMES.size(): await mixer(Course.new(i))
		var started := Time.get_ticks_msec()
		while Time.get_ticks_msec()-started < 1000:
			active_voices = active_voices.filter(func(handle: WeakRef) -> bool: return handle.get_ref()!=null)
			if active_voices.is_empty(): break
			await process_frame
		expect(active_voices.is_empty(),"Mixer retained %d playbacks after scene teardown"%active_voices.size())
	print(checks," engine and mix checks, ",failures," failures")
	Profile.close_game(self,int(failures>0))
