extends SceneTree
## Follow the actual UI input path, including releases, noise and multiple
## players. Fake device IDs only supply events. No hardware is required.
const Devices = preload("res://race/devices.gd")
const Controls = preload("res://race/controls.gd")
const Glyphs = preload("res://ui/glyphs.gd")
const Profile = preload("res://core/profile.gd")
const Race = preload("res://race/race.gd")
var checks := 0
var bad := 0
const ID := 12


func expect(ok: bool,label: String) -> void:
	checks+=1
	if ok: return
	if bad<12: push_error(label)
	bad+=1


func key(code: Key,on := true,repeat := false) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = on
	e.echo = repeat
	return e


func button(code: JoyButton,slot := 0,on := true) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = code
	e.device = ID+slot
	e.pressed = on
	return e


func motion(axis: JoyAxis,value: float,slot := 0) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	e.device = ID+slot
	return e


func mouse(dir: Vector2) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.relative = dir
	e.position = Vector2(837.,202.)
	return e


func click(index: MouseButton,on := true) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.position = Vector2(866.,55.)
	e.button_index = index
	e.pressed = on
	return e


func check_source(expected: int,msg: String) -> void:
	expect(Devices.source==expected,msg+" source")
	expect(Devices.pointer_visible==(expected==Devices.MOUSE),msg+" cursor follows deliberate input")
	if DisplayServer.get_name()!="headless":
		expect(Input.mouse_mode==(Input.MOUSE_MODE_VISIBLE if expected==Devices.MOUSE else Input.MOUSE_MODE_HIDDEN),msg+" cursor mode")
	var actual := Devices.select(["Enter"],[JOY_BUTTON_A],[Glyphs.MOUSE_LEFT])
	expect(actual==[["Enter"],[Glyphs.MOUSE_LEFT],[JOY_BUTTON_A]][expected],msg+" navigation")
	expect(Devices.select(["Shift"],[JOY_BUTTON_A])==([JOY_BUTTON_A] if expected==Devices.PAD else ["Shift"]),msg+" driving key")


func noise() -> void:
	Devices.axes.clear()
	Devices.observe(key(KEY_D))
	for i in 4:
		for axis: JoyAxis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y,JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y,JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
			var trigger := axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]
			expect(not Devices.observe(motion(axis,.041,i)),"ignore drift")
			expect(Devices.observe(motion(axis,.141 if trigger else .22,i)),"initial movement")
			expect(Devices.controller==ID+i,"source device")
			Devices.observe(mouse(Vector2(4,1)))
			for j in range(1,7):
				expect(not Devices.observe(motion(axis,(.141 if trigger else .22)+j*.012,i)),"jitter")
			check_source(Devices.MOUSE,"steady input")
			expect(Devices.observe(motion(axis,.62,i)),"deliberate increase")
			Devices.observe(key(KEY_A))
			expect(not Devices.observe(motion(axis,.41,i)),"ignore release")
			check_source(Devices.KEYBOARD,"analog return")
			if not trigger: expect(Devices.observe(motion(axis,-.28,i)),"changed sign")
			expect(not Devices.observe(motion(axis,.02,i)),"stick center")
			Devices.forget(ID+i)
	Devices.observe(button(JOY_BUTTON_X))
	for quiet: InputEvent in [key(KEY_Q,false),key(KEY_Q,true,true),click(MOUSE_BUTTON_LEFT,false),mouse(Vector2.ZERO),mouse(Vector2.ONE)]:
		expect(not Devices.observe(quiet),"ignore release, echo or drift")
		check_source(Devices.PAD,"remaining on pad")
	expect(Devices.observe(mouse(Vector2(1.,1.))),"accumulate real mouse movement")
	check_source(Devices.MOUSE,"slow pointer")
	expect(Devices.observe(click(MOUSE_BUTTON_WHEEL_UP)),"wheel")
	expect(not Devices.observe(button(JOY_BUTTON_X,0,false)),"button up")
	Devices.observe(button(JOY_BUTTON_RIGHT_SHOULDER))
	Devices.forget(ID)
	check_source(Devices.KEYBOARD,"disconnect")


func held() -> void:
	var control := Controls.new()
	for i in 4:
		var channel := ID+i
		var pedal := motion(JOY_AXIS_TRIGGER_RIGHT,.87,i)
		Input.parse_input_event(pedal)
		Input.flush_buffered_events()
		control.poll(i,1,channel)
		expect(control.using_pad and control.gas>.7,"trigger priority P%d"%i)
		var k: Key = Controls.keys[0]
		Input.parse_input_event(key(k))
		Input.flush_buffered_events()
		control.poll(i,1,channel)
		for j in 17:
			control.poll(i,1,channel)
			expect(not control.using_pad,"held RT cannot steal keyboard P%d"%i)
		var nx := button(JOY_BUTTON_A,i)
		Input.parse_input_event(nx)
		Input.flush_buffered_events()
		for j in 17:
			control.poll(i,1,channel)
			expect(control.using_pad and control.boost,"held keys cannot steal pad P%d"%i)
		control.hint(Devices.MOUSE)
		control.poll(i,1,channel)
		expect(not control.using_pad and control.boost,"pointer updates only presentation")
		# In a split race the key belongs exclusively to another seat.
		var split := Controls.new()
		split.poll(i,4,channel)
		expect(split.using_pad and split.boost and split.gas<.99,"keyboard cannot override pad P%d"%i)
		var kb := Controls.new()
		kb.poll(i,4,Controls.Seating.KEYBOARD)
		expect(kb.gas==1. and not kb.boost and not kb.using_pad,"one keyboard P%d"%i)
		for e: InputEvent in [button(JOY_BUTTON_A,i,false),key(k,false),motion(JOY_AXIS_TRIGGER_RIGHT,0.,i)]:
			Input.parse_input_event(e)
		Input.flush_buffered_events()
		control.poll(i,1,channel)
		expect(not control.using_pad and not control.boost and control.gas==0.,"release all P%d"%i)


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.settings.quality = 0
	Profile.resume_menu = false
	run.call_deferred()


func run() -> void:
	noise()
	held()
	change_scene_to_file("res://menu/menu.tscn")
	await scene_changed
	var menu := current_scene
	await process_frame
	root.push_input(button(JOY_BUTTON_X),true)
	check_source(Devices.PAD,"menu button")
	root.push_input(mouse(Vector2(17,3)),true)
	check_source(Devices.MOUSE,"menu pointer")
	root.push_input(key(KEY_Q),true)
	check_source(Devices.KEYBOARD,"menu key")
	root.push_input(motion(JOY_AXIS_LEFT_X,.41),true)
	check_source(Devices.PAD,"menu stick")
	menu.show_page("Car",0)
	root.push_input(key(KEY_H),true)
	check_source(Devices.KEYBOARD,"assistance shortcut")
	root.push_input(button(JOY_BUTTON_Y),true)
	check_source(Devices.PAD,"assistance button")
	root.push_input(click(MOUSE_BUTTON_LEFT),true)
	check_source(Devices.MOUSE,"garage click")
	for seats in [1,4]:
		Profile.players = seats
		Profile.mode = Profile.MULTI if seats>1 else Profile.QUICK
		Profile.track = 1
		if seats>1:
			Controls.Seating.begin(ID,[ID,ID+1,ID+2,ID+3])
			for i in range(1,seats): Controls.Seating.join(ID+i)
		change_scene_to_file("res://race/race.tscn")
		await scene_changed
		var game := current_scene as Race
		game.set_physics_process(false)
		for i in seats:
			game.drivers[i].input.pad = ID+i
			game.drivers[i].input.hint(Devices.KEYBOARD)
		if not game.intro: game.start_intro()
		root.push_input(button(JOY_BUTTON_X),true)
		check_source(Devices.PAD,"flyover")
		root.push_input(click(MOUSE_BUTTON_LEFT),true)
		expect(game.intro!=null,"scenery click leaves flyover running")
		var launch := click(MOUSE_BUTTON_LEFT)
		launch.position=game.intro.start_button().get_center()
		root.push_input(launch,true)
		expect(not game.intro,"start button in flyover")
		check_source(Devices.MOUSE,"skip")
		for i in seats:
			root.push_input(button(JOY_BUTTON_X,i),true)
			for j in seats:
				var active := game.drivers[j].input.using_pad
				expect(active==(j==i),"isolated P%d pad prompt at P%d"%[i,j])
			check_source(Devices.PAD,"player %d"%i)
			var input := game.drivers[i].input
			expect(Glyphs.binding(i,5,input.using_pad)==[JOY_BUTTON_A],"boost glyph")
			root.push_input(key(Controls.keys[0]),true)
			expect(input.using_pad==(seats>1) and Glyphs.binding(i,5,false)==[Controls.key_name(i,5)],"keyboard routing P%d"%i)
			input.hint(Devices.KEYBOARD)
		for i in seats: root.push_input(button(JOY_BUTTON_RIGHT_SHOULDER,i),true)
		root.push_input(mouse(Vector2(13.,0.)),true)
		for i in seats:
			expect(game.drivers[i].input.using_pad==(seats>1),"mouse does not take a pad %d"%i)
		game.pause_race()
		root.push_input(button(JOY_BUTTON_X),true)
		expect(game.overlay.visible,"paused pad")
		check_source(Devices.PAD,"board pad")
		root.push_input(key(KEY_D),true)
		check_source(Devices.PAD if seats>1 else Devices.KEYBOARD,"board keyboard")
		root.push_input(click(MOUSE_BUTTON_RIGHT),true)
		expect(not game.overlay.visible,"mouse resume")
		check_source(Devices.MOUSE,"board pointer")
		for i in seats:
			root.push_input(button(JOY_BUTTON_X,i),true)
			game.controller_changed(ID+i,false)
			expect(game.overlay.visible and not game.drivers[i].input.using_pad,"pause on disconnect")
			if seats>1: game.controller_changed(ID+i,true)
			game.action("Continue")
		Controls.Seating.clear()
	# A headless game may complete six frames before its dummy audio driver
	# has retired even one buffer. Check the actual playbacks after unload.
	var voices: Array[WeakRef] = []
	for kind in ["AudioStreamPlayer","AudioStreamPlayer3D"]:
		for source in current_scene.find_children("*",kind,true,false):
			if source.playing and source.has_stream_playback():
				voices.append(weakref(source.get_stream_playback()))
	var total := voices.size()
	var started := Time.get_ticks_msec()
	unload_current_scene()
	await process_frame
	while not voices.is_empty() and Time.get_ticks_msec()-started<1200:
		voices = voices.filter(func(ref: WeakRef) -> bool: return ref.get_ref()!=null)
		if not voices.is_empty(): await process_frame
	if OS.get_cmdline_user_args().has("--mix"):
		expect(total>=4,"Four-seat test had no active motors")
		expect(voices.is_empty(),"Four-seat test retained %d playbacks"%voices.size())
		print("Retired ",total-voices.size(),"/",total," playbacks in ",Time.get_ticks_msec()-started," ms")
	print("Devices ",checks," checks, ",bad," failures")
	await Profile.close_game(self,int(bad>0))
