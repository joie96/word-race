extends Node3D
const Lang = preload("res://i18n/language.gd")
const Profile = preload("res://core/profile.gd")
const Prizes = preload("res://core/prizes.gd")
const Course = preload("res://race/course.gd")
const Vehicle = preload("res://race/vehicle.gd")
const Stage = preload("res://race/stage.gd")
const Driver = preload("res://race/driver.gd")
const Impact = preload("res://race/impact.gd")
const Rumble = preload("res://race/rumble.gd")
const Seating = preload("res://race/seating.gd")
const Devices = preload("res://race/devices.gd")
const Controls = preload("res://race/controls.gd")
const Camera = preload("res://race/chase.gd")
const HUD = preload("res://ui/hud.gd")
const Board = preload("res://ui/board.gd")
const Sound = preload("res://core/sound.gd")
const TrackObjects = preload("res://race/objects.gd")
const Rivals = preload("res://race/rivals.gd")
const Ghost = preload("res://race/ghost.gd")
const Intro = preload("res://ui/intro.gd")
const Flyby = preload("res://race/flyby.gd")
const Field = preload("res://world/radiance.gd")
const COAST_TIME := 1.8

var course: Course
var stage := Stage.new()
var sound := Sound.new()
var props := TrackObjects.new()
var ghost: Ghost
var rivals: Rivals
var overlay := Board.new()
var drivers: Array[Driver] = []
var impacts := Impact.new()
var order: Array[Driver] = []
var cameras: Array[Camera] = []
var huds: Array[HUD] = []
var hud_pending := false
var countdown := 3.0
var elapsed := 0.0
var remaining := -1.0
var finished := false
var trial := false
var school := false
var input_enabled := true
var mixers: Array[Rumble] = []
var success := false
var changing_scene := false
var pause_owner := 0
var interrupted_pause := -1
var menu_axis := 0
var intro: Intro
const INTRO_SECONDS := Flyby.DURATION
var director: Flyby
var intro_time := 0.
var occlusion_before:=false
var intro_camera: Camera3D
var lighting: Field
var presentation := preload("res://race/presentation.gd").new()


func _ready() -> void:
	occlusion_before=get_viewport().use_occlusion_culling
	Devices.sync_pointer()
	Profile.read_profile()
	Profile.prepare()
	Profile.apply_display(get_viewport(),Profile.players)
	trial = Profile.mode==Profile.TRIAL
	school = Profile.mode==Profile.SCHOOL
	course = Course.new(Profile.track)
	add_child(stage)
	stage.build(course,Profile.settings.quality,Profile.players)
	add_child(props)
	props.build(course,Profile.players)
	var roster := Profile.starting_grid()
	var time_duel := Profile.mode==Profile.MULTI_TRIAL
	for i in roster.size():
		var human := i<Profile.players
		var model: int = roster[i]
		var driver := Driver.new(course,i,model,human,trial or school or time_duel)
		var rig := Vehicle.new()
		add_child(rig)
		var paint:=Profile.valid_paint(model,Profile.paints[i]) if human else 0
		rig.build(model,paint-1,Profile.settings.quality>0 and human)
		if Profile.settings.quality>0 and (human or (Profile.settings.quality==2 and DisplayServer.get_name()!="headless")):
			rig.add_wake(course.id,not human)
		rig.on_deck = true
		if DisplayServer.get_name()!="headless": rig.prepare_charge(not human)
		if human:
			driver.input.pad = Controls.device(i,Profile.players)
			driver.input.using_pad = driver.input.pad>=0 and (Profile.players>1 or Devices.source==Devices.PAD)
		driver.rig = rig
		driver.draw_vehicle(0)
		if human:
			driver.cue.connect(sound.play.bind(i))
			mixers.append(Rumble.new(driver))
		drivers.append(driver)
	order = drivers.duplicate()
	if Profile.settings.quality>0 and DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().has("--no-probes"):
		var survey := Field.new()
		if survey.read(course):
			lighting = survey
			lighting.bind(drivers)
			lighting.bind_track([stage.deck.surface,stage.deck.glass])
	_rank()
	if time_duel:
		rivals = Rivals.new()
		rivals.build(drivers)
	if trial:
		ghost = Ghost.new()
		ghost.setup(self,drivers[0])
	for i in Profile.players:
		_make_view(i)
	for d in drivers: presentation.watch(d.rig,d)
	for cam in cameras: presentation.watch(cam)
	if ghost and ghost.rig: presentation.watch(ghost.rig)
	overlay.seats = drivers
	add_child(overlay)
	overlay.choice.connect(action)
	overlay.moved.connect(sound.play.bind("move"))
	add_child(sound)
	sound.start(course.id,drivers,stage.scenery.roofs,stage.scenery.sound_sites,stage.level_y,Sound.Space.site_world(course.track_id))
	sound.bind_hunt(stage.scenery.hunter)
	Input.joy_connection_changed.connect(controller_changed)
	if not Profile.testing or OS.get_cmdline_user_args().has("--intro"):
		start_intro()
	else:
		sound.play("count")


func start_intro() -> void:
	if intro: return
	intro_time = 0.
	director=Flyby.new()
	director.make(course,drivers[0].pose(),stage.scenery.roofs)
	intro = Intro.new()
	add_child(intro)
	move_child(intro,overlay.get_index())
	intro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if Profile.players>1:
		for h in huds: h.get_parent().hide()
		intro_camera = Camera3D.new()
		if rivals: intro_camera.cull_mask = cameras[0].cull_mask
		add_child(intro_camera)
		intro_camera.current = true
		stage.observe(intro_camera)
	else:
		huds[0].hide()
		intro_camera = cameras[0]
	_intro_camera()


func _intro_camera() -> void:
	var pos := intro_time/INTRO_SECONDS
	var index := floori(pos)%Flyby.CUTS
	var fraction := pos-floorf(pos)
	intro.phase = fraction
	intro.clip = index
	intro.ramp_title = "Landing" if director.landing else ("Launch" if director.launch else "Fork")
	intro.queue_redraw()
	director.record(intro_camera,index,fraction)


func skip_intro() -> void:
	if not intro: return
	intro.queue_free()
	intro = null
	if Profile.players>1:
		intro_camera.queue_free()
		for h in huds: h.get_parent().show()
	else:
		huds[0].show()
		cameras[0].follow(drivers[0],0,true)
	intro_camera = null
	director=null
	sound.play("count")


func _make_view(i: int) -> void:
	var camera := Camera.new()
	var hud := HUD.new()
	var count := Profile.players
	if count==1:
		add_child(camera)
		camera.install_effect(self)
		add_child(hud)
	else:
		var frame := Control.new()
		add_child(frame)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.clip_contents = true
		var region := Profile.screen_rect(count,i)
		frame.anchor_left = region.position.x
		frame.anchor_right = region.end.x
		frame.anchor_top = region.position.y
		frame.anchor_bottom = region.end.y
		frame.offset_left = 1
		frame.offset_right = -1
		frame.offset_top = 1
		frame.offset_bottom = -1
		# The canvas is authored at 1280 × 720. A stretching
		# SubViewportContainer uses those logical units as render pixels.
		# Size the 3D buffers from the actual output, keeping the HUD on
		# the shared, full-resolution canvas and the divider outside.
		var screen := TextureRect.new()
		screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(screen)
		screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var viewport := SubViewport.new()
		screen.add_child(viewport)
		viewport.world_3d = get_world_3d()
		viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		screen.texture = viewport.get_texture()
		var resize := func(): size_view(frame,viewport)
		frame.resized.connect(resize)
		get_viewport().size_changed.connect(resize)
		resize.call()
		Profile.apply_display(viewport,count)
		viewport.add_child(camera)
		camera.install_effect(viewport)
		frame.add_child(hud)
	if stage.scenery.watershed:camera.get_viewport().use_occlusion_culling=true
	camera.setup(i)
	camera.follow(drivers[i],0,true)
	stage.observe(camera)
	cameras.append(camera)
	hud.setup(drivers[i],drivers)
	huds.append(hud)


func size_view(frame: Control,viewport: SubViewport) -> void:
	var scale := get_viewport().get_stretch_transform().get_scale()
	var pixels := Vector2i((frame.size*scale).round()).maxi(2)
	if viewport.size!=pixels: viewport.size = pixels


func _process(_delta: float) -> void:
	if drivers.is_empty() or changing_scene or overlay.reveal: return
	if is_physics_processing() and not overlay.visible and countdown<0. and not intro:
		presentation.show_at(Engine.get_physics_interpolation_fraction())
	stage.deck.contacts(drivers,props.panel_finish,rivals!=null)
	if rivals: rivals.present(drivers,cameras)
	props.clear_camera(cameras,not intro,intro_camera)
	if not intro: stage.scenery.sightline.update(cameras)
	if lighting: lighting.update(drivers)
	# Godot can flush CanvasItem redraws between physics steps. A slow
	# frame would then pay the full cost of all four displays repeatedly.
	# Submit only the last state, including the presented radar positions.
	if hud_pending:
		for hud in huds: hud.queue_redraw()
		hud_pending = false


func _physics_process(dt: float) -> void:
	if overlay.visible or changing_scene: return
	presentation.restore()
	stage.advance(dt,drivers if not intro else [])
	if intro:
		props.advance(dt,elapsed)
		# Only a fresh start action can release the grid. The preview
		# has its own clock, independent of lap limits and perfect starts.
		intro_time = fposmod(intro_time+dt,Flyby.PERIOD)
		_intro_camera()
		sound.environment(dt,0.,intro_camera)
		return
	var old := ceili(countdown)
	countdown -= dt
	if absf(countdown)<.000001: countdown = 0.
	if old>0 and countdown<=0.:
		for d in drivers: d.release_grid()
	if old>0 and old!=ceili(countdown):
		sound.play("go" if countdown<=0 else "count")
	if countdown<=0:
		elapsed += dt
		_advance(dt)
		if is_physics_processing(): presentation.record(dt)
	else:
		for d in drivers:
			if d.human and input_enabled: d.input.read(d.slot,Profile.players,false,dt)
			d.grid_step(dt,countdown)
	# Render switches after collection and the wall occupancy check for this tick.
	props.advance(dt,elapsed)
	for i in Profile.players:
		if input_enabled and not finished: mixers[i].update(dt,countdown>0.,not Profile.testing)
		elif mixers[i].running: mixers[i].stop()
		var hud := huds[i]
		hud.countdown = countdown
		hud.elapsed = elapsed
		hud.remaining = remaining
		if ghost: hud.ghost_delta = ghost.comparison
	hud_pending = true
	sound.drive(drivers,dt,cameras)
	if stage.scenery.hunter: sound.hunt(stage.scenery.hunter,cameras,dt)


func _advance(dt: float) -> void:
	for d in drivers:
		if d.finish:
			if elapsed-d.finish<COAST_TIME: d.coast(dt)
			else: d.rig.hide()
			continue
		if d.human:
			if input_enabled: d.input.read(d.slot,Profile.players,d.air_controls(),dt)
		else: d.think(dt,elapsed,drivers)
		d.step(dt,elapsed)
	if not rivals: _collide()
	course.update_gate_occupancy(drivers,elapsed)
	for d in drivers:
		if d.missed_time<=0. and (not d.finish or elapsed-d.finish<=dt): props.collect(d,d.previous_distance)
	_rank()
	var done := 0
	for d in drivers:
		if d.rig.visible or d.reentry>0. or d.missed_time>0.: d.draw_vehicle(dt)
		if d.finish>0 and d.human: done += 1
	for i in Profile.players:
		var driver := drivers[i]
		if driver.rig.visible or driver.missed_time>0.:
			cameras[i].follow(driver,dt)
		elif done<Profile.players:
			_spectate(i,dt)
	if ghost: ghost.update(elapsed,drivers[0])
	if not rivals and done>0 and done<Profile.players:
		if remaining<0: remaining = 30.0
		remaining -= dt
	if school and (Profile.lesson_done(drivers[0]) or elapsed>=120.):
		_result()
	elif done==Profile.players or (remaining>=-dt and remaining<=0 and done>0):
		_result()


func _spectate(index: int, dt: float) -> void:
	# Keep the same driver through overtakes. Cut only when they finish.
	var hud := huds[index]
	var camera := cameras[index]
	var cut := not hud.watching or hud.watching.finish>0
	if cut:
		for candidate in order:
			if candidate.human and not candidate.finish:
				hud.watching = candidate
				camera.cull_mask = cameras[candidate.slot].cull_mask
				break
	camera.follow(hud.watching,dt,cut,true)


func _collide() -> void:
	impacts.collide(drivers)


func _rank() -> void:
	order.sort_custom(func(a: Driver,b: Driver) -> bool:
		if a.finish and b.finish: return a.finish<b.finish
		if a.finish or b.finish: return a.finish>0
		return a.ranked_distance>b.ranked_distance)
	for i in order.size():
		var d := order[i]
		d.rank = i+1
		if rivals and i and d.finish>0. and roundi(d.finish*1000.)==roundi(order[i-1].finish*1000.):
			d.rank=order[i-1].rank


func silence_pads() -> void:
	for mixer in mixers: mixer.stop()


func _exit_tree() -> void:
	if get_viewport():get_viewport().use_occlusion_culling=occlusion_before
	silence_pads()


func _result() -> void:
	silence_pads()
	if finished: return
	finished = true
	var before:=Prizes.new()
	var player := drivers[0]
	var title := Lang.text("PLACE %d")%player.rank if not trial else "FINISH"
	var note := Lang.text("Best lap   ")+Profile.format_time(player.best_lap)+Lang.text("     /     %d rings     /     %d tricks")%[player.rings,player.tricks]
	var actions := ["Restart","Back to Menu"]
	if Profile.mode in [Profile.QUICK,Profile.TRIAL,Profile.MULTI,Profile.MULTI_TRIAL]:
		actions.insert(1,"Select Track")
	var event:Profile.Cup.RoundResult
	if school:
		success = Profile.complete_lesson(player,elapsed)
		title = "LESSON PASSED" if success else "TRY AGAIN"
		if success:
			if Profile.next_lesson()>=0:actions.push_front("Next Lesson")
			else:actions.reverse()
			note = "%s     /     %s"%[Profile.LESSONS[Profile.lesson],Profile.format_time(elapsed)]
		else: note = Profile.LESSON_GOALS[Profile.lesson]
		Profile.save()
		huds[0].hide()
		sound.pause(true,false)
		overlay.show_board(title,note,[player],actions,before.changes())
		return
	Profile.tour_result(course.track_id,drivers)
	var last_series := -1
	var ceremony := {}
	var standing := player.rank
	if not rivals:
		Profile.record("lap",player.best_lap)
		Profile.record("rings",player.rings,true)
		if player.rank<=3 and player.finish>0 and not trial:
			Profile.medals[course.track_id] = maxi(Profile.medals[course.track_id],4-player.rank)
			Profile.register_rings(course.track_id,player.collected)
		if Profile.laps==3 and not trial: Profile.record("race",player.finish)
	match Profile.mode:
		Profile.TRIAL:
			if Profile.record("trial",player.finish):
				ghost.save(player.model)
				title = "NEW RECORD"
			note = Lang.text("Best lap   ")+Profile.format_time(player.best_lap)+Lang.text("     /     Record   ")+Profile.format_time(Profile.best("trial",course.track_id))
		Profile.MULTI_TRIAL:
			title = "TIE" if order[1].rank==1 else order[0].label+Lang.text(" WINS")
			var best := player
			for entry in drivers:
				if entry.best_lap>0. and (best.best_lap<=0. or entry.best_lap<best.best_lap): best = entry
			var fastest := PackedStringArray()
			for entry in drivers:
				if roundi(entry.best_lap*1000.)==roundi(best.best_lap*1000.): fastest.append("P%d"%(entry.slot+1))
			note = Lang.text("Total time   %s     /     Fastest lap    %s   %s")%[Profile.format_time(order[0].finish)," + ".join(fastest),Profile.format_time(best.best_lap)]
		Profile.CUP,Profile.MULTI_CUP:
			var cup := Profile.cup()
			# Retain the actual finishing order for the heat and replay. The
			# independent standings include this heat exactly once.
			event=cup.award(order)
			var info := "%s   •   %d / %d"%[cup.name_text(),cup.stage,cup.length]
			if cup.stage==cup.length:
				standing=event.places[player.slot]
				if cup.length==cup.full_length(): last_series=cup.series
				var winner:=drivers[event.places.find(1)]
				title = Lang.text("CUP WIN   /   ")+winner.label if Profile.players>1 else ("CUP WIN" if winner==player else Lang.text("CUP   /   PLACE %d")%standing)
				note = Lang.text("%s   •   %s wins with %d points")%[info,winner.label,event.points[winner.slot]]
				var local_rank:=standing
				for d in drivers:
					if d.human:local_rank=mini(local_rank,event.places[d.slot])
				ceremony={"cup":cup.series,"name":cup.name_text(),"level":cup.difficulty,
					"count":cup.length,"positions":cup.placings.duplicate(),"rank":local_rank}
				cup.finish(Profile.records,winner.slot,local_rank)
				actions = ["Replay Cup","Back to Menu"]
			else:
				title = "CUP STANDINGS"
				note = Lang.text("%s   •   Next up at %s")%[info,Course.ALL_NAMES[cup.track_id()]]
				actions = ["Next Race","Back to Menu"]
		Profile.MULTI:
			title = order[0].label+Lang.text(" WINS")
			for d in order:
				if d.human:
					note = Lang.text("P%d in place %d     /     %s     /     %d rings")%[d.slot+1,d.rank,Vehicle.NAMES[d.model],d.rings]
					break
	# Ordinary races keep their own results, timers and post-race actions.
	# Independent rewards are saved together, then shown after the results.
	Profile.result_task(player,standing,last_series)
	for driver in drivers:
		if driver.human:Profile.award_paint(driver)
	Profile.save()
	for h in huds: h.hide()
	sound.pause(true,false)
	Seating.select(0)
	overlay.owner_slot = 0
	if event:
		overlay.show_cup(event,order,title,note,actions,ceremony,before.changes())
	else:
		overlay.show_board(title,note,order,actions,before.changes())


func pause_race(slot := 0,notice := "") -> void:
	if finished or changing_scene or (overlay.visible and notice.is_empty()): return
	pause_owner = clampi(slot,0,Profile.players-1)
	menu_axis = 0
	silence_pads()
	sound.pause(true)
	sound.play("section" if notice.is_empty() else "locked")
	var time_label := Profile.format_time(elapsed) if elapsed else "00:00.000"
	var title := "PAUSED" if Profile.players==1 else Lang.text("PAUSED   /   P%d")%(pause_owner+1)
	var text := Lang.text("Lap %d of %d    /    %s")%[drivers[pause_owner].lap,Profile.laps,time_label]
	if not notice.is_empty(): text = notice
	# A guest can always resume their own pause. Only P1 can change
	# the shared race by restarting or leaving for the main menu.
	var options := ["Continue","Restart","Back to Menu"] if pause_owner==0 else ["Continue"]
	overlay.owner_slot = pause_owner
	Seating.select(pause_owner)
	if Seating.open and not Seating.missing.is_empty(): options=["Back to Menu"]
	overlay.show_board(title,text,[],options)


func controller_changed(id: int, connected: bool) -> void:
	var seat := Seating.changed(id,connected)
	if not connected: silence_pads()
	if changing_scene: return
	for i in mini(drivers.size(),Profile.players):
		var control := drivers[i].input
		if not connected and control.pad==id:
			seat = i
			control.pad = Seating.MISSING if Seating.open else Seating.KEYBOARD
			control.hint(Devices.KEYBOARD)
		if connected and seat==i:
			control.pad = id
			control.hint(Devices.PAD)
	if not finished and seat>=0:
		if Seating.open and not Seating.missing.is_empty():
			# The reconnect notice temporarily belongs to P1. Remember a
			# guest's own pause across any number of unplugged controllers.
			if interrupted_pause<0: interrupted_pause = pause_owner if overlay.visible else 0
			var waiting := Seating.places.find(Seating.MISSING)
			pause_race(0,Lang.text("Connect the gamepad for P%d to resume.")%(waiting+1))
		elif not connected:
			pause_race(0,"Gamepad disconnected. Reconnect it or use the keyboard.")
		elif overlay.visible:
			var restored := interrupted_pause if interrupted_pause>=0 else pause_owner
			interrupted_pause = -1
			pause_race(restored,Lang.text("P%d gamepad connected.")%(seat+1))
	if overlay.visible:
		Seating.select(overlay.owner_slot)
		overlay.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not Profile.testing:
		pause_race()


func pad_slot(id: int) -> int:
	if Profile.players==1: return 0
	for i in mini(Profile.players,drivers.size()):
		if drivers[i].input.pad==id or Seating.gamepad(i)==id: return i
	return -1


func pause_key(event: InputEvent) -> int:
	if event is InputEventJoypadButton:
		return pad_slot(event.device) if event.pressed and event.button_index==JOY_BUTTON_START else -1
	if not event is InputEventKey or not event.pressed or event.echo: return -1
	if event.keycode==KEY_ESCAPE:
		if overlay.visible: return 0
		return maxi(0,Seating.keyboard_slot()) if Profile.players>1 else 0
	return -1


func owns_menu(event: InputEvent,slot: int) -> bool:
	if Profile.players==1: return true
	if event is InputEventJoypadButton or event is InputEventJoypadMotion: return pad_slot(event.device)==slot
	return Seating.accepts(slot,event)


func update_prompts(event: InputEvent) -> void:
	if not Devices.observe(event): return
	if Seating.open:
		var slot := pad_slot(event.device) if Devices.source==Devices.PAD else Seating.keyboard_slot()
		if event is InputEventMouse: slot = overlay.owner_slot if overlay.visible else 0
		if slot>=0: Seating.remember(slot)
	# Shared navigation changes immediately. Driving and combo prompts
	# stay local to the person who just moved a stick or pressed a key.
	if overlay.visible: overlay.queue_redraw()
	if intro: intro.queue_redraw()
	for i in mini(Profile.players,drivers.size()):
		var control := drivers[i].input
		if Devices.source==Devices.PAD:
			if control.pad!=event.device and Controls.device(i,Profile.players)!=event.device: continue
		elif Profile.players>1:
			if Controls.device(i,Profile.players)!=Seating.KEYBOARD: continue
		elif i!=0: continue
		control.hint(Devices.source)
		huds[i].queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_node_ready() or changing_scene: return
	var seat := pause_key(event)
	if seat>=0:
		get_viewport().set_input_as_handled()
		if overlay.visible and seat!=0 and (finished or seat!=pause_owner): return
		update_prompts(event)
		Seating.remember(seat)
		if not overlay.visible: pause_race(seat)
		elif not finished: action("Continue")
		else: board_back()
		return
	if overlay.visible:
		board_input(event)
		return
	if intro and not owns_menu(event,0):
		get_viewport().set_input_as_handled()
		return
	update_prompts(event)
	if not intro: return
	if intro.tasks.handle(event,intro.size):
		sound.play("section")
		intro.queue_redraw()
		get_viewport().set_input_as_handled()
		return
	var accept: bool = event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and intro.start_button().has_point(event.position)
	if event is InputEventKey:
		accept = event.pressed and not event.echo and event.keycode in [KEY_ENTER,KEY_KP_ENTER]
	if event is InputEventJoypadButton: accept = event.pressed and event.button_index==JOY_BUTTON_A
	if accept:
		skip_intro()
		get_viewport().set_input_as_handled()


func board_input(event: InputEvent) -> void:
	var owner := overlay.owner_slot
	var main_back := owns_menu(event,0) and Controls.host_back(event)
	if not main_back and not owns_menu(event,owner):
		get_viewport().set_input_as_handled()
		return
	# Deal with controller buttons and keyboard edges here, before
	# Godot's shared ui_accept/ui_cancel shortcuts can reach a Button.
	update_prompts(event)
	var step := 0
	var confirm := false
	var cancel := main_back
	if event is InputEventMouse:
		if not cancel: return
	elif event is InputEventJoypadMotion and event.axis==JOY_AXIS_LEFT_Y:
		var direction := Board.UI.axis_step(event.axis_value,menu_axis)
		if direction!=menu_axis: step = direction
		menu_axis = direction
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_A: confirm = true
			JOY_BUTTON_B: cancel = true
			JOY_BUTTON_DPAD_UP: step = -1
			JOY_BUTTON_DPAD_DOWN: step = 1
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_SPACE,KEY_ENTER,KEY_KP_ENTER: confirm = not event.echo
			KEY_ESCAPE: cancel = not event.echo
			KEY_UP: step = -1
			KEY_DOWN: step = 1
	get_viewport().set_input_as_handled()
	if cancel:
		board_back()
		return
	var current := maxi(0,overlay.buttons.find(get_viewport().gui_get_focus_owner()))
	if step: overlay.buttons[wrapi(current+step,0,overlay.buttons.size())].grab_focus()
	elif confirm: overlay.buttons[current].pressed.emit()


func board_back() -> void:
	if finished and overlay.review_heat():
		sound.play("back")
		return
	action("Back to Menu" if finished else "Continue")


func action(item: String) -> void:
	if changing_scene: return
	if Seating.open and not Seating.missing.is_empty() and item!="Back to Menu":
		sound.play("locked")
		return
	if item == "Continue":
		if finished:
			if overlay.advance():
				sound.play("section")
				if not overlay.reveal:return
				# The results have been read. Stop rendering the race behind
				# the full-screen reward, especially the four split views.
				for cam in cameras:
					if cam.lens:cam.lens.hide()
					if cam.get_viewport() is SubViewport:cam.get_viewport().render_target_update_mode=SubViewport.UPDATE_DISABLED
					elif cam.current:cam.clear_current(false)
			return
		overlay.hide()
		sound.pause(false)
		sound.play("back")
		return
	silence_pads()
	changing_scene = true
	if item in ["Back to Menu","Select Track"]:
		Profile.resume_picker = item=="Select Track"
		Profile.resume_menu = true
		get_tree().change_scene_to_file("res://menu/menu.tscn")
		return
	sound.confirm_race()
	if item == "Next Lesson": Profile.lesson = maxi(0,Profile.next_lesson())
	if item=="Replay Cup": Profile.start_cup()
	get_tree().reload_current_scene()
