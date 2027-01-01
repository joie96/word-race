extends SceneTree
## Menu through to results. Always isolated from the real player profile.
const Pilot = preload("res://tests/pilot.gd")
const Profile = preload("res://core/profile.gd")
const Quality = preload("res://core/quality.gd")
const Course = preload("res://race/course.gd")
const Vehicle = preload("res://race/vehicle.gd")
const Controls = preload("res://race/controls.gd")
const Race = preload("res://race/race.gd")
const Driver = preload("res://race/driver.gd")

var failures := 0
var checks := 0


func _initialize() -> void:
	Profile.testing = true
	Profile.loaded = true
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		push_error(message)
		failures += 1


func tap(key: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event)
		await process_frame


func pad(button: JoyButton,id:=0) -> void:
	for down in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.device = id
		event.pressed = down
		root.push_input(event)
		await process_frame


func run() -> void:
	var start := Time.get_ticks_msec()
	change_scene_to_file("res://menu/menu.tscn")
	await scene_changed
	var menu := current_scene
	check(menu.page=="Start","Title")
	await tap(KEY_ENTER)
	check(menu.page=="Main Menu" and root.gui_get_focus_owner().text=="SINGLE PLAYER","Main focus")
	await pad(JOY_BUTTON_DPAD_DOWN)
	check(menu.cursor==1,"Pad navigation")
	await pad(JOY_BUTTON_A)
	check(menu.page=="Multiplayer","Pad selection")
	await pad(JOY_BUTTON_B)
	check(menu.page=="Main Menu","Pad back")
	await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	check(menu.page=="Options" and not menu.items.any(func(item):return str(item).to_upper()=="STEERING ASSIST"),"Options without shared steering")
	await tap(KEY_ENTER)
	check(menu.page==Quality.MAIN,"Display options reachable from Options")
	var selector: int = menu.items.find(Quality.PRESET)
	check(selector>=0,"Graphics preset available")
	if selector<0:
		quit(1)
		return
	for i in selector: await tap(KEY_DOWN)
	check(menu.cursor==selector,"Preset keyboard focus")
	var before := Quality.preset(Profile.settings.quality)
	await tap(KEY_LEFT)
	check(Quality.preset(Profile.settings.quality)==before-1,"Select medium with the keyboard")
	await tap(KEY_RIGHT)
	check(Quality.preset(Profile.settings.quality)==before,"Restore high with the keyboard")
	await tap(KEY_ESCAPE)
	check(menu.page=="Options","Return from display settings")
	menu.choose("Controls")
	menu.choose("Change Bindings")
	menu.choose("Keyboard")
	check(menu.page=="Remap Controls","Open remapping page")
	await tap(KEY_ENTER)
	check(menu.listening,"Keyboard capture")
	await tap(KEY_ESCAPE)
	check(not menu.listening and menu.page=="Remap Controls" and Controls.keys[0]==KEY_W,"Cancel capture")
	await tap(KEY_ENTER)
	await tap(KEY_UP)
	check(Controls.keys[0]==KEY_UP and not Controls.keys.has(KEY_W),"Rebind the only keyboard")
	menu.choose("Reset to Defaults")
	check(Controls.keys==Controls.KEYS,"Restore chosen player controls")
	menu.back()
	menu.choose("Gamepad P2")
	check(menu.buttons[2].disabled and not menu.buttons[0].disabled,"Analog bindings protected")
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_Y)
	check(Controls.pads[1][0]==JOY_BUTTON_Y and Controls.pads[1][10]==Controls.RT and Controls.pads[0]==Controls.BUTTONS,"Capture pad and swap in one slot")
	menu.choose("Reset to Defaults")
	check(Controls.pads[1]==Controls.BUTTONS,"Restore controller")
	menu.back()
	menu.back()
	menu.back()
	await tap(KEY_ESCAPE)
	check(menu.page=="Main Menu","Return from settings")
	menu.choose("Multiplayer")
	Controls.Seating.begin(-1,[2,1,0])
	for id in [2,1,0]: Controls.Seating.join(id)
	menu.choose("Continue")
	menu.choose("Quick Race")
	menu.choose("Medium")
	for i in 4:
		check(menu.page=="Car" and menu.slot==i,"Player %d vehicle page"%i)
		if i==0:
			var click := InputEventMouseButton.new()
			click.position = Vector2(231,625+(menu.size.y-720.)*.5)
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			root.push_input(click,true)
			await process_frame
			click.pressed = false
			root.push_input(click,true)
			await process_frame
		elif i==2: await pad(JOY_BUTTON_Y,1)
		elif i==3:
			await pad(JOY_BUTTON_Y)
			await pad(JOY_BUTTON_Y)
		check(Profile.steering[i]==i,"Independent steering P%d"%i)
		menu.choose(Vehicle.NAMES[Profile.CAPTAINS[i]])
	check(Profile.steering==[0,1,2,3],"Garage leaves earlier selections intact")
	menu.back()
	check(menu.slot==3 and menu.page=="Car","Edit last car")
	for i in 7: menu.back()
	check(menu.page=="Main Menu","Multiplayer back stack")
	check(menu.items==["Single Player","Multiplayer","Options","Quit"],"Normal modes only")
	menu.choose("Single Player")
	menu.choose("Quick Race")
	check(menu.page=="Difficulty","Race options")
	menu.choose("Easy")
	await tap(KEY_RIGHT)
	check(Profile.paints[0]==0 and menu.inspect_paint==1,"only the original is free")
	menu.select_paint(1)
	check(Profile.paints[0]==0 and menu.paint_hint!="","Design requires unlocking")
	await tap(KEY_LEFT)
	check(Profile.paints[0]==0,"Back to team paint")
	menu.choose("Reefline GT")
	check(menu.page=="Select Cup","Cup selection")
	menu.choose(Profile.Cup.NAMES[0])
	check(menu.page=="Track","Track selection")
	menu.choose(Course.NAMES[0])
	await scene_changed
	var race := current_scene as Race
	check(race!=null,"Race loaded")
	if not race: quit(1); return
	check(race.stage.deck.get_child_count()>10 and race.course.roads.size()==13,"Cube road")
	check(race.stage.scenery.total>110 and race.course.jumps.size()==2,"Cube landmarks")
	check(race.drivers.size()==6 and race.drivers[1].rig.body.has_node("Wheels/RearLeft"),"Race grid")
	var player := race.drivers[0]
	check(player.steering_help==0,"Disabled assistance reaches the starting grid")
	race.start_intro()
	await pad(JOY_BUTTON_A)
	check(race.intro==null and race.huds[0].visible,"Intro skip")
	await pad(JOY_BUTTON_B)
	check(not race.overlay.visible,"Controller brake does not pause")
	var body_bounds := AABB()
	for piece in player.rig.body.get_children():
		if piece is MeshInstance3D:
			body_bounds = body_bounds.merge(piece.transform*piece.mesh.get_aabb())
	check(body_bounds.size.z>4.5 and body_bounds.size.z<4.78,"Reefline GT end to end")
	var wheels := player.rig.wheels
	check(wheels.get_child_count()==4,"Four wheels")
	Vehicle.roll(player.rig.body,.42,1)
	check(is_equal_approx(wheels.get_child(0).get_meta("angle"),-1),"Tyre radius")
	check(wheels.get_child(0).basis.x.z>.3 and is_zero_approx(wheels.get_child(2).basis.x.z),"Front steering")
	check(absf(race.course.length_m-3141.956)<.05,"Volt Vault surveyed lap")
	await tap(KEY_ESCAPE)
	var frozen := race.countdown
	await process_frame
	check(race.overlay.visible and race.countdown==frozen,"Pause")
	await pad(JOY_BUTTON_START)
	check(not race.overlay.visible,"Controller resume")
	race.pause_race()
	await pad(JOY_BUTTON_A)
	check(not race.overlay.visible,"Controller overlay accept")
	race.pause_race()
	race.overlay.buttons[1].grab_focus()
	await pad(JOY_BUTTON_A)
	if current_scene==null: await scene_changed
	race = current_scene
	race.set_physics_process(false)
	player = race.drivers[0]
	check(race.elapsed==0 and race.countdown>2.7,"Restart")
	var grid := player.distance
	check(grid< -68. and grid> -71. and absf(player.lane-4.08)<.01,"Sixth grid box")
	var accelerator := InputEventKey.new()
	accelerator.keycode = KEY_W
	accelerator.pressed = true
	Input.parse_input_event(accelerator)
	Input.flush_buffered_events()
	for i in 360: race._physics_process(1./60)
	check(player.speed>41. and player.distance-grid>68.,"Throttle over the first three seconds")
	for i in 26: race._physics_process(1./60)
	accelerator = accelerator.duplicate()
	accelerator.pressed = false
	Input.parse_input_event(accelerator)
	Input.flush_buffered_events()
	check(player.speed>15 and player.distance>18,"Input / acceleration")
	race.input_enabled = false
	player.input.gas = 1
	player.input.boost = true
	for token in 32: player.collect(token)
	var charge := player.nitro
	for i in 10: race._physics_process(1./60)
	check(player.nitro<charge and player.boosting,"Nitro consumption")
	player.input.boost = false
	player.input.steer = 1
	player.input.drift = true
	for i in 4: race._physics_process(1./60)
	check(player.drift,"Drift")
	player.input.drift = false
	player.input.steer = 0
	var seen := [602,2187]
	for i in range(44000):
		if i%8==0: Pilot.command(player,race.props,0)
		race._physics_process(1./120)
		if seen.size() and player.distance>=seen[0]:
			print("Jump ",seen[0]," charge ",player.rig.charge.visible," jet ",player.rig.jets.visible," phase ",player.flight," FOV ",race.cameras[0].fov," speed ",player.speed," branch ",player.road_id)
			var sufficient_view := race.cameras[0].fov>(70. if player.launch_long else 66.) and race.cameras[0].fov<76.
			check(player.rig.charge!=null and player.rig.charge.visible and player.rig.jets.visible==(player.boosting or player.rig.jet_power>.02) and sufficient_view and player.speed>63,"Jump %d"%seen.pop_front())
		if race.finished: break
	check(race.finished and seen.is_empty(),"Finish all three laps")
	check(player.lap==3 and player.finish>100 and player.best_lap>25,"Lap timing")
	await pad(JOY_BUTTON_B)
	if current_scene==null: await scene_changed
	menu = current_scene
	check(menu.page=="Main Menu","Return to menu")
	menu.choose("Single Player")
	menu.choose("Time Trial")
	menu.choose("Double Barrel")
	check(menu.page=="Car" and not menu.loading,"locked time trial vehicle")
	menu.choose("Boltfang")
	menu.choose(Profile.Cup.NAMES[1])
	menu.choose("Nimbus Rise")
	await scene_changed
	race = current_scene
	check(race.drivers.size()==1 and race.ghost!=null and race.trial,"Time trial")
	race.set_physics_process(false)
	race.input_enabled = false
	player = race.drivers[0]
	player.input.gas = 1.
	for i in range(15000):
		if i%4==0: Pilot.command(player,race.props,1,true)
		race._physics_process(1./60)
		if race.finished: break
	check(player.tricks>=3 and player.finish>0 and race.finished,"Cloud stunts")
	check(Profile.best("trial",1)==player.finish and race.ghost.recording.size()>200,"Ghost recording")
	race.action("Back to Menu")
	await scene_changed
	menu = current_scene
	menu.choose("Single Player")
	menu.choose("Cups")
	menu.choose(Profile.Cup.NAMES[0])
	menu.choose("Easy")
	menu.choose("Boltfang")
	var roster := []
	for n in Profile.Cup.CALENDAR.size():
		await scene_changed
		race = current_scene
		check(race.course.id==Profile.Cup.CALENDAR[n] and race.drivers[0].model==16,"Cup stage %d"%n)
		race.set_physics_process(false)
		race.input_enabled = false
		if n==0: roster = race.drivers.map(func(d): return d.model)
		check(race.drivers.map(func(d): return d.model)==roster,"Stable cup opponents")
		for i in range(46000):
			if i%8==0: Pilot.command(race.drivers[0],race.props,Profile.Cup.CALENDAR[n])
			race._physics_process(1./120)
			if race.finished: break
		check(race.finished and Profile.cup().stage==(n+1)%Profile.Cup.CALENDAR.size(),"Cup result")
		check(race.overlay.title=="RACE RESULTS" and race.overlay.board==race.order,"finishing order")
		race.action("Continue")
		check(race.overlay.totals.reduce(func(a,b):return a+b)==28*(n+1),"Points conservation")
		if n+1<Profile.Cup.CALENDAR.size(): race.action("Next Race")
		else: race.action("Back to Menu")
	await scene_changed
	menu = current_scene
	for n in 3:
		menu.choose("Single Player")
		menu.choose("Quick Race")
		menu.choose("Medium" if n==2 else "Easy")
		menu.choose("Snapfire")
		menu.choose(Profile.Cup.NAMES[0])
		menu.choose(Course.NAMES[n])
		await scene_changed
		race = current_scene
		check(race.course.id==n and race.drivers[0].model==1,"Quick race %d"%n)
		check(Profile.difficulty==(1 if n==2 else 0),"Chosen difficulty %d"%n)
		race.set_physics_process(false)
		race.input_enabled = false
		player = race.drivers[0]
		player.input.gas = 1
		# Follow lines of rings using only the actual steering / accelerator inputs.
		for i in range(39000):
			if i%8==0: Pilot.command(player,race.props,n)
			race._physics_process(1./120)
			if race.finished: break
		print("Paint ",n," time ",player.finish," place ",player.rank," rings ",player.rings," tricks ",player.tricks)
		check(race.finished and Profile.paint_open(1,1) and Profile.paint_count(1)==1,"Snapfire earns only Strike Point on its own course")
		check(race.overlay.next_prize==0,"Wait for results")
		for i in race.overlay.prizes.size():race.action("Continue")
		if not race.finished:
			quit(failures)
			return
		race.action("Back to Menu")
		await scene_changed
		menu = current_scene
	menu.choose("Single Player")
	menu.choose("Quick Race")
	menu.choose("Easy")
	menu.select_paint(0)
	await tap(KEY_LEFT)
	check(Profile.paints[0]==0 and menu.inspect_paint==4,"Keyboard preview")
	await pad(JOY_BUTTON_DPAD_LEFT)
	check(Profile.paints[0]==0 and menu.inspect_paint==3,"Gamepad preview")
	menu.select_paint(0)
	await tap(KEY_RIGHT)
	check(Profile.paints[0]==1 and menu.inspect_paint==-1,"Keyboard changes design")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	check(Profile.paints[0]==1 and menu.inspect_paint==2,"Gamepad previews another design")
	await pad(JOY_BUTTON_DPAD_LEFT)
	menu.choose("Snapfire")
	menu.choose(Profile.Cup.NAMES[1])
	menu.choose(Course.NAMES[1])
	await scene_changed
	race = current_scene
	var player_color: Color = race.drivers[0].rig.enamel[0].get_shader_parameter("lacquer")
	check(player_color.is_equal_approx(Profile.Designs.primary(1,1)),"Paint used in the race")
	print(checks," checks, ",failures," failures, ",Time.get_ticks_msec()-start," ms")
	await process_frame
	quit(failures)
