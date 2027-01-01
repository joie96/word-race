extends SceneTree
## Production path with a private user:// directory. Uses real saves, the
## automatic intro and scene changes, with no writes to the driver's profile.
const Seating = preload("res://race/seating.gd")
const Profile = preload("res://core/profile.gd")
const Race = preload("res://race/race.gd")
const Course = preload("res://race/course.gd")
const Vehicle = preload("res://race/vehicle.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Profile.storage = "user://qa-release/"
	DirAccess.make_dir_recursive_absolute(Profile.storage)
	run.call_deferred()


func expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		push_error(label)
		failures += 1


func open_menu() -> Node:
	change_scene_to_file("res://menu/menu.tscn")
	await scene_changed
	var menu := current_scene
	if menu.page=="Start": menu.choose("Start")
	return menu


func cycle_help(backwards := false, pad := false,device := 7) -> void:
	# Deliver real press and release events through the menu, including
	# event consumption. The gamepad has a private synthetic device ID.
	for down in [true,false]:
		if pad:
			var y := InputEventJoypadButton.new()
			y.device = device
			y.button_index = JOY_BUTTON_Y
			y.pressed = down
			root.push_input(y,true)
		else:
			var h := InputEventKey.new()
			h.keycode = KEY_H
			h.shift_pressed = backwards
			h.pressed = down
			root.push_input(h,true)


func click_help(menu: Node,level: int) -> void:
	var between := (float(menu.STEER_X[level])+float(menu.STEER_X[level+1]))*.5
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.position = Vector2(between,menu.size.y*.5+268.)
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		root.push_input(click,true)


# Check the actual race countdown across four seats. Sample the two
# edges of the half beat and the adjacent non-qualifying ticks together.
func simultaneous_starts(race: Race) -> void:
	var press := [299,300,359,360]
	var dt := 1./120.
	race.input_enabled = false
	expect(race.countdown==3.,"Countdown starts at three")
	for tick in range(1,361):
		for i in 4:
			race.drivers[i].input.gas = float(tick>=press[i])
		race._physics_process(dt)
		if tick==300: expect(is_equal_approx(race.countdown,.5),"Final half beat begins")
		if tick==359: expect(race.countdown>0. and race.elapsed==0.,"Last pre-green sample")
	expect(race.countdown==0. and race.elapsed>0.,"Go on the exact next tick")
	for i in 4:
		var d := race.drivers[i]
		expect(is_equal_approx(d.jet_cost(),37.5/d.boost_factor) and is_equal_approx(d.thrust_rate(),2.03*d.boost_factor) and is_equal_approx(d.jet_limit(),d.vmax+20.5*d.boost_factor) and d.jet_force()==74.,"Fixed NitroX P%d"%(i+1))
		var valid := i==1 or i==2
		expect(d.perfect_start==valid and (d.launch_time>0.)==valid,"Half-beat start P%d"%(i+1))
		expect(d.nitro==28. and d.boosting==valid and d.boost_used==0. and d.boost_seconds==0.,"Separate start pulse P%d"%(i+1))
		d.input.gas = 0.
	race.input_enabled = true


func run() -> void:
	var base := "C:/isolated/Godot/app_userdata/World Race/"
	expect(Profile.profile_folder(base+"Graphics26/")==base,"Windows release keeps saves above the graphics cache")
	expect(Profile.profile_folder((base+"Graphics26").replace("/","\\"))==base,"Windows path separators")
	expect(Profile.profile_folder(base)=="user://","Editor and previous builds")
	expect(Profile.profile_folder("C:/unrelated/Graphics26/")=="user://","No profile path outside this project")
	Profile.settings.laps = 2
	Profile.settings.quality = 0
	Profile.settings.blur = 0
	Profile.records.set_value("designs","car25",15)
	Profile.cup().stage = 1
	Profile.cup().cars[0] = 28
	Profile.cup().difficulty = 1
	Profile.cup().points = [10,7,5,3,2,1]
	Profile.medals[0] = 3
	var rings := Profile.collected(11)
	for j in 50: rings[j] = 1
	Profile.register_rings(11,rings)
	for car in [25,35]: Profile.records.set_value("unlocks","car%d"%car,true)
	Profile.paints = [1,2,3,0]
	Profile.steering.fill(1)
	Profile.save()
	expect(not Profile.save_error and FileAccess.file_exists(Profile.storage.path_join(Profile.FILE)),"Private user:// save")
	Profile.records = ConfigFile.new()

	Profile.settings.laps = 5
	Profile.settings.quality = 2
	Profile.cup().stage = 0
	Profile.cup().cars[0] = 0
	Profile.medals.fill(0)
	var menu := await open_menu()
	expect(not Profile.testing and Profile.paint_count(25)==4 and Profile.paint_count(0)==0 and Profile.cup().stage==1 and Profile.medals[0]==3,"Load on normal boot")
	expect(Profile.settings.laps==2 and Profile.settings.quality==0,"Read options")
	menu.choose("Single Player")
	menu.choose("Cups")
	expect(menu.items.size()==9 and menu.cursor==0,"Current championship focused")
	menu.choose(Profile.Cup.NAMES[0])
	expect(menu.items.has("Resume"),"Continue available")
	cycle_help(true)
	expect(Profile.steering==[0,1,1,1],"Set P1 before continuing cup")
	menu.choose("Resume")
	await scene_changed
	var race := current_scene as Race
	expect(race.course.id==2 and race.drivers[0].model==28 and Profile.difficulty==1 and Profile.cup().points[0]==10,"Continue cup")
	expect(race.drivers[0].steering_help==0,"Apply steering to continued cup")
	expect(race.intro!=null and not race.stage.env.glow_enabled and not race.cameras[0].lens,"Automatic flyover / performance mode")
	race.set_physics_process(false)
	for i in roundi(Race.Flyby.PERIOD*120.)+126: race._physics_process(1./120.)
	expect(race.intro!=null and race.countdown==3. and race.intro.clip==0 and race.elapsed==0.,"Flyover wraps with grid waiting")
	var start_key := InputEventKey.new()
	start_key.pressed=true
	start_key.keycode=KEY_ENTER
	race._input(start_key)
	expect(race.intro==null and race.countdown==3.,"Enter starts countdown")
	race.action("Back to Menu")
	await scene_changed
	menu = current_scene
	menu.choose("Single Player")
	menu.choose("Quick Race")
	menu.choose("Medium")
	menu.choose(Vehicle.NAMES[36])
	expect(menu.page=="Car" and menu.showroom.locked and not menu.loading,"locked car")
	menu.choose(Vehicle.NAMES[35])
	menu.choose(Profile.Cup.NAMES[0])
	menu.choose(Course.NAMES[14])
	await scene_changed
	race = current_scene
	expect(race.course.id==14 and race.drivers[0].model==35 and Profile.difficulty==1 and race.intro!=null,"Manual choice of last classic track")
	race.action("Back to Menu")
	await scene_changed
	menu = current_scene
	menu.choose("Options")
	expect(not Profile.settings.has("nitrox") and not menu.items.has("NitroX²"),"Fixed NitroX rules without a selector")
	expect(menu.SETTINGS.size()==menu.KEYS.size() and menu.VALUES.size()==menu.KEYS.size(),"Option labels and values match")
	var split: int = menu.items.find("2-Player Split")
	var layout: int = Profile.settings.vertical
	menu.focus_index(split)
	menu.adjust(1)
	expect(Profile.settings.vertical==1-layout,"Split orientation still changes independently")
	menu.adjust(-1)
	cycle_help()
	expect(not menu.items.any(func(item):return str(item).to_upper()=="STEERING ASSIST") and Profile.steering==[0,1,1,1],"No global steering entry or shortcut")
	menu.choose(Profile.Quality.MAIN)
	menu.focus_index(menu.items.find(Profile.Quality.PRESET))
	menu.adjust(1)
	menu.adjust(1)
	menu.back()
	menu.back()
	menu.choose("Multiplayer")
	Seating.begin(-1,[7,8,9])
	for id in [7,8,9]: Seating.join(id)
	menu.choose("Continue")
	menu.choose("Quick Race")
	menu.choose("Easy")
	for i in 4:
		menu.choose(Vehicle.NAMES[3])
		expect(menu.slot==i and menu.page=="Car" and menu.showroom.locked,"unlicensed vehicle rejected P%d"%i)
		expect(menu.page=="Car" and menu.slot==i,"Current garage seat P%d"%(i+1))
		match i:
			0:
				cycle_help(true)
				expect(Profile.steering==[3,1,1,1],"Reverse cycling wraps")
				cycle_help(false,true)
				expect(Profile.steering[0]==3,"Guest cannot set P1")
				for level in 4:
					click_help(menu,level)
					expect(Profile.steering[0]==level,"Click steering segment %d"%level)
				click_help(menu,0)
			1:
				cycle_help(false,true)
				menu.back()
				expect(menu.slot==0 and Profile.steering==[0,2,1,1],"Going back keeps both entries")
				menu.choose(Vehicle.NAMES[25])
				for j in 3: cycle_help(false,true)
			2: cycle_help(false,true,8)
			3:
				click_help(menu,3)
				expect(Profile.steering[3]==3,"Shared pointer reaches the P4 garage")
				click_help(menu,1)
				for j in 2: cycle_help(false,true,9)
		menu.focus_index(25)
		menu.select_paint(i+1)
		menu.choose(Vehicle.NAMES[25])
	expect(menu.page=="Select Cup" and menu.menu_seat()==0,"Host picks the cup")
	var selected := Profile.Cup.new(4,3).event(1)
	menu.choose(Profile.Cup.NAMES[3])
	expect(Profile.steering==[0,1,2,3] and menu.page=="Track","Garage keeps independent preferences")
	if not menu.items.has(Course.ALL_NAMES[selected]):
		expect(false,"Current mixed calendar matches the actual track menu")
		quit(failures)
		return
	menu.choose(Course.ALL_NAMES[selected])
	await scene_changed
	race = current_scene
	expect(race.course.track_id==selected and race.intro!=null and race.intro_camera.current and race.huds.size()==4,"Multiplayer intro")
	expect(Profile.laps==2 and Profile.settings.quality==2 and race.stage.env.glow_enabled,"Graphics settings on all views")
	race.skip_intro()
	var paints := []
	for i in 4:
		expect(race.drivers[i].model==25,"licensed vehicle P%d"%i)
		expect(race.drivers[i].steering_help==i,"Apply steering P%d"%(i+1))
		var camera := race.cameras[i]
		var viewport := camera.get_viewport()
		expect(viewport is SubViewport and viewport.msaa_3d==Viewport.MSAA_2X and is_equal_approx(viewport.scaling_3d_scale,1.) and not camera.lens,"Independent P%d viewport with speed effect disabled"%i)
		var paint: Color = race.drivers[i].rig.enamel[0].get_shader_parameter("lacquer")
		expect(paint not in paints and paint==Profile.Designs.primary(25,i+1) and race.drivers[i].rig.design_id==i+1,"P%d retains independently selected design"%(i+1))
		paints.append(paint)
	race.set_physics_process(false)
	simultaneous_starts(race)
	race.countdown = -.2
	race.elapsed = 106.
	for i in 4:
		var d := race.drivers[i]
		d.speed = 78.
		d.lap = 2
		d.lap_start = 50.
		d.distance = 2.*race.course.length_m-.1-i*7.2
	# Lapped opponents also collide through the start line. Move them clear
	# of the finishing straight to exercise simultaneous timing and saving.
	for i in range(4,6):
		race.drivers[i].distance = race.course.length_m*1.7 + 11.*i
		race.drivers[i].speed = 71.
		race.drivers[i].lap = 2
	for tick in 65: race._physics_process(1./120.)
	expect(race.finished and not Profile.save_error and race.overlay.board.size()==6,"Ordinary multiplayer save at finish")
	var saved := ConfigFile.new()
	expect(saved.load(Profile.storage.path_join(Profile.FILE))==OK and saved.get_value(Profile.record_group(selected),"lap",0.)>0,"Reload new lap")
	expect(saved.get_value("cup","stage",0)==1 and saved.get_value("cup","points0",0)==10,"Other modes preserve cup")
	expect(not saved.has_section_key("garage","assist0"),"Preferences stored separately")
	expect(saved.load(Profile.storage.path_join(Profile.OPTIONS))==OK,"Reload preferences")
	for i in 4:
		expect(saved.get_value("garage","assist%d"%i,-1)==i,"Persistent steering P%d"%(i+1))
	expect(not saved.has_section_key("options","assist"),"No obsolete global switch in save")
	if OS.get_cmdline_user_args().has("--close-race"):
		var count := 0
		for link in root.close_requested.get_connections():
			print("Close hook ",link.callable)
			if link.callable.get_method()=="close_game": count += 1
		expect(not auto_accept_quit and count==1,"Single game close handler after repeated scene changes")
		print(checks," production profile checks, ",failures," failures")
		if failures:
			quit(failures)
			return
		root.close_requested.emit()
		return
	# Exercise the real way out after a finished split-screen race. Let
	# pending GPU work on the four independent viewports complete first.
	await process_frame
	await process_frame
	race.action("Back to Menu")
	await scene_changed
	menu = current_scene
	if menu.page=="Start": menu.choose("Start")
	menu.choose("Quit")
	expect(menu.page=="Quit" and menu.items.has("Quit Game"),"Quit confirmation from the main menu")
	await process_frame
	await process_frame
	print(checks," production profile checks, ",failures," failures")
	if failures: quit(failures)
	else: menu.choose("Quit Game")


func _finalize() -> void:
	print("SceneTree closed")
