extends SceneTree
const Profile = preload("res://core/profile.gd")
const Devices = preload("res://race/devices.gd")
var folder := ProjectSettings.globalize_path("res://../Build/Previews")
func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	run.call_deferred()

func snap(name: String) -> void:
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	print("Page ",name," ",current_scene.page," / ",current_scene.cursor)
	var img := root.get_texture().get_image()
	img.save_jpg(folder.path_join("menu-"+name+".jpg"),.96)

func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	# Live keyboard or controller input must not advance a scripted page.
	root.gui_disable_input = true
	Profile.resume_menu = false
	DirAccess.make_dir_recursive_absolute(folder)
	change_scene_to_file("res://menu/menu.tscn")
	await scene_changed
	var menu := current_scene
	menu.set_process_input(false)
	if OS.get_cmdline_user_args().has("--devices"):
		for id in Profile.Fleet.NAMES.size():Profile.records.set_value("designs","car%d"%id,15)
		for width in [1280,960]:
			root.size = Vector2i(width,720)
			for spec in [[Profile.Quality.MAIN,1],[Profile.Quality.MAIN,4],[Profile.Quality.MAIN,6],[Profile.Quality.EXTRA,1],[Profile.Quality.EXTRA,3],["Vibration",0],["Vibration",5],["Controls",4],["Car",2],["Track",4],["Main Menu",0]]:
				menu.show_page(spec[0],spec[1])
				for mode in [Devices.PAD,Devices.MOUSE,Devices.KEYBOARD]:
					if spec[0] in [Profile.Quality.MAIN,Profile.Quality.EXTRA,"Vibration","Controls"] and mode!=spec[1]%3: continue
					Devices.source = mode
					menu.canvas.queue_redraw()
					await snap("input-%s-%d-%d-%d"%[spec[0],spec[1],mode,width])
		menu.show_page("Quit")
		menu.choose("Quit Game")
		return
	if OS.get_cmdline_user_args().has("--controls"):
		for width in [1280,960]:
			root.size = Vector2i(width,720)
			for spec in [["Start",0],["Car",2],["Track",4],["Controls",0],["Controls",1],["Controls",2],["Driving School",2]]:
				menu.show_page(spec[0],spec[1])
				await snap("%s-%d-%d"%[spec[0],spec[1],width])
			for use_pad in [true,false]:
				menu.bind_slot = 0
				menu.bind_pad = use_pad
				menu.show_page("Remap Controls",0)
				await snap(("pad" if use_pad else "keys")+"-%d"%width)
				menu.choose("Throttle")
				await snap(("pad-listen" if use_pad else "keys-listen")+"-%d"%width)
				menu.end_capture()
		menu.show_page("Quit")
		menu.choose("Quit Game")
		return
	menu.show_page("Start")
	await snap("start")
	menu.choose("Start")
	await snap("main")
	menu.choose("Single Player")
	await snap("solo")
	menu.choose("Quick Race")
	await snap("difficulty")
	menu.choose("Easy")
	for i in [0,1,2,3,7,18,22,32,36]:
		menu.show_page("Car",i)
		await snap("car%d"%i)
	for id in Profile.Fleet.NAMES.size():Profile.records.set_value("designs","car%d"%id,15)
	menu.show_page("Car",16)
	for i in 4:
		menu.select_paint(i+1)
		await snap("colour%d"%i)
	menu.select_paint(0)
	Profile.records.erase_section("designs")
	menu.choose("Boltfang")
	Profile.medals[0] = 3
	Profile.medals[2] = 1
	Profile.track = 0
	Profile.record("race",141.06)
	for i in 15:
		menu.focus_index(i)
		await snap("track%d"%i)
	Profile.mode = Profile.TRIAL
	menu.show_page("Track",2)
	await snap("trial")
	Profile.track = 9
	Profile.record("trial",251.08)
	menu.show_page("Track",9)
	await snap("trial-best")
	Profile.mode = Profile.QUICK
	menu.show_page("Car",1)
	menu.select_paint(3)
	await snap("design3")
	Profile.mode = Profile.CUP
	menu.show_page("Car",13)
	await snap("license")
	menu.show_page("Cups")
	await snap("cup")
	Profile.cup().stage = 2
	menu.show_page("Cups")
	await snap("continue")
	Profile.cup().stage = 0
	menu.show_page("Difficulty",2)
	await snap("levels")
	menu.show_page("Driving School",3)
	await snap("training")
	menu.show_page("Multiplayer")
	await snap("players")
	menu.show_page("Main Menu")
	menu.show_page("Options",1)
	await snap("settings")
	menu.show_page("Controls",0)
	await snap("keyboard")
	menu.show_page("Controls",1)
	await snap("controller")
	menu.show_page("Controls",2)
	await snap("inputs")
	menu.choose("Change Bindings")
	await snap("bind-list")
	menu.choose("Keyboard")
	menu.choose("Throttle")
	await snap("bind-key")
	menu.back()
	menu.back()
	menu.choose("Gamepad P3")
	await snap("bind-pad")
	Profile.players = 4
	menu.slot = 3
	Profile.steering[3] = 3
	root.size = Vector2i(1680,720)
	menu.show_page("Car",2)
	await snap("wide")
	menu.show_page("Track",11)
	await snap("wide-track")
	root.size = Vector2i(960,720)
	menu.show_page("Car",18)
	await snap("small-vehicle")
	menu.show_page("Track",6)
	await snap("small-track")
	menu.show_page("Main Menu")
	await snap("narrow")
	menu.show_page("Quit")
	menu.choose("Quit Game")
