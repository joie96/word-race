extends SceneTree
## Use the real menu and race input dispatch. The scorecard never becomes
## a focus target and the same accept key still starts the event.
const P = preload("res://core/profile.gd")
const Tasks = preload("res://core/event_tasks.gd")
const Devices = preload("res://race/devices.gd")
const Seating = preload("res://race/seating.gd")
const Menu = preload("res://menu/menu.gd")
const Race = preload("res://race/race.gd")
var failures := 0
var checks := 0
var photos := ""


class Source extends Node:
	var injecting := false

	func send(event: InputEvent) -> void:
		injecting = true
		get_viewport().push_input(event,true)
		injecting = false

	func _input(_event: InputEvent) -> void:
		if not injecting: get_viewport().set_input_as_handled()

var source: Source


func _initialize() -> void:
	if not "--test" in OS.get_cmdline_user_args():
		quit(1)
		return
	P.loaded = true
	P.testing = true
	P.records = ConfigFile.new()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--photos="): photos = arg.trim_prefix("--photos=")
	P.settings.quality = 0 if photos.is_empty() else 2
	P.settings.laps = 3
	run.call_deferred()


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if ok: return
	if failures<12: push_error(reason)
	failures+=1


func pad(button: JoyButton,slot := 0) -> void:
	for down in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		event.device = slot
		source.send(event)


func key(code: Key,echo := false) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.pressed = down
		event.echo = echo
		event.keycode = code
		event.physical_keycode = code
		source.send(event)


func click(point: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.pressed = down
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		source.send(event)


func photo(label: String) -> void:
	if photos.is_empty(): return
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	expect(image.get_size()==root.size,"rendered size matches requested viewport")
	expect(image.save_jpg(photos.path_join(label+".jpg"),.975)==OK,"save "+label)


func inspect_cups() -> void:
	change_scene_to_file("res://menu/menu.tscn")
	await scene_changed
	var menu := current_scene as Menu
	source = Source.new()
	menu.add_child(source)
	P.mode = P.CUP
	P.difficulty = 0
	P.select_cup(1)
	menu.show_page("Difficulty",0)
	await process_frame
	var panel := menu.tasks
	expect(menu.cup_setup() and panel.rows.size()==3 and not panel.opened,"new cup starts on calendar")
	await photo("calendar")
	pad(JOY_BUTTON_Y)
	expect(panel.opened and menu.buttons[0].has_focus() and menu.cursor==0,"Y without moving cursor")
	await photo("cup")
	key(KEY_V,true)
	expect(panel.opened,"ignore echo")
	key(KEY_V)
	expect(not panel.opened and menu.cup_setup(),"V hides")
	click(panel.button(menu.size).get_center())
	expect(panel.opened and menu.cup_setup(),"left click")
	pad(JOY_BUTTON_A)
	expect(menu.page=="Car" and not panel.opened,"confirm still opens garage")
	menu.back()
	expect(menu.cup_setup() and not panel.opened,"no state leak")
	P.select_cup(0)
	menu.show_page("Difficulty",0)
	key(KEY_V)
	await photo("cup-easy")
	expect(panel.opened and panel.rows.size()==1 and "Hard" in panel.alternative,"higher level visible")
	pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_DPAD_DOWN)
	expect(menu.cursor==2 and panel.rows.size()==2 and panel.rows[0].id==30,"live cursor and new car")
	expect(P.difficulty==0 and panel.alternative.is_empty(),"preview is read only")
	await photo("cup-hard")
	P.mode = P.MULTI_CUP
	P.players = 2
	Seating.begin(0,[0,1])
	Seating.join(1)
	P.select_cup(1)
	menu.show_page("Difficulty",0)
	pad(JOY_BUTTON_Y,1)
	expect(not panel.opened,"no guest menu control")
	pad(JOY_BUTTON_Y)
	expect(panel.opened,"host in multiplayer")
	click(panel.button(menu.size).get_center())
	expect(not panel.opened,"mouse with pad host")
	Seating.clear()


func inspect_intro(count: int) -> void:
	P.players = count
	P.mode = P.QUICK if count==1 else P.MULTI
	P.track = 0 if count==1 else 1
	P.difficulty = 2
	P.cars = [1,9,13,26]
	for car in P.cars: P.records.set_value("unlocks","car%d"%car,true)
	if count>1:
		Seating.begin(0,[0,1,2,3])
		for i in range(1,count): Seating.join(i)
	change_scene_to_file("res://race/race.tscn")
	await scene_changed
	var race := current_scene as Race
	race.set_physics_process(false)
	source = Source.new()
	race.add_child(source)
	race.start_intro()
	race.intro_time = 1.85
	race._intro_camera()
	await process_frame
	var intro := race.intro
	var panel := intro.tasks
	expect(not panel.opened and panel.rows.size()==(3 if count==1 else 5),"unobstructed race")
	var box := panel.panel(intro.size)
	expect(box.end.y<intro.size.y-247. and box.end.x<intro.size.x-310.,"panel clear of track title and camera cut")
	expect(not intro.start_button().intersects(panel.button(intro.size)),"buttons separate")
	if count>1:
		pad(JOY_BUTTON_Y,1)
		expect(not panel.opened,"P2 cannot change the shared intro")
	pad(JOY_BUTTON_Y)
	expect(panel.opened and race.intro!=null and race.countdown==3.,"open without starting race")
	expect(Devices.source==Devices.PAD,"controller hints")
	race._physics_process(.05)
	expect(race.intro_time>1.85 and panel.opened,"preview keeps playing")
	await photo("intro" if count==1 else "local")
	click(panel.button(intro.size).get_center())
	expect(not panel.opened and race.intro!=null,"pointer toggles only the panel")
	if count==1:
		key(KEY_V)
		expect(panel.opened and Devices.source!=Devices.PAD,"keyboard toggle")
		await photo("keyboard")
		key(KEY_V,true)
		expect(panel.opened,"held key")
		key(KEY_V)
		expect(not panel.opened,"keyboard hides panel")
		await photo("closed")
		key(KEY_V)
		key(KEY_ENTER)
	else:
		pad(JOY_BUTTON_Y)
		pad(JOY_BUTTON_A)
	expect(race.intro==null and not race.finished,"start from expanded panel")
	Seating.clear()


func run() -> void:
	if not photos.is_empty():
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280,720)
		root.content_scale_size = Vector2i(1280,720)
		await process_frame
		await RenderingServer.frame_post_draw
	await inspect_cups()
	await inspect_intro(1)
	await inspect_intro(4)
	print("Task panels ",checks," checks, ",failures," failures")
	await P.close_game(self,int(failures>0))
