extends SceneTree
## Drive the full menu -> garage -> race transition twice from the test runner.
## Windows only. The runner redirects app data so no player settings are used.
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Vehicle = preload("res://race/vehicle.gd")
const Race = preload("res://race/race.gd")

func _initialize() -> void:
	var home := OS.get_environment("APPDATA").replace("\\","/").trim_suffix("/")
	var data := OS.get_user_data_dir().replace("\\","/")
	if not home.contains("/Build/") or not data.begins_with(home+"/") or not OS.get_cmdline_user_args().has("--test"):
		push_error("A local Build data folder is required for this test")
		quit(1)
		return
	boot.call_deferred()

func phase(label: String)->void:
	print("BOOT ",label," ",Time.get_ticks_msec()," ms  pipelines ",
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS)," ",
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH)," ",
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE)," ",
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW))

func boot():
	var args := OS.get_cmdline_user_args()
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(3840,2160) if "--4k" in args else Vector2i(1920,1080)
	var id := 6
	if "--track" in args: id=int(args[args.find("--track")+1])
	phase("enter")
	change_scene_to_file("res://menu/menu.tscn")
	await scene_changed
	await RenderingServer.frame_post_draw
	phase("menu")
	var menu=current_scene
	for key in ["Start","Single Player","Quick Race","Medium"]:
		menu.choose(key)
		for j in 4: await process_frame
	if menu.page!="Car":
		push_error("Garage page "+menu.page)
		await Profile.close_game(self,1)
		return
	menu.show_page("Car",19)
	for j in 12:await process_frame
	phase("garage")
	menu.choose(Vehicle.NAMES[19])
	if menu.page!="Car" or not menu.showroom.locked:
		push_error("Locked garage preview did not remain in the garage")
		await Profile.close_game(self,1)
		return
	menu.choose(Vehicle.NAMES[16])
	for j in 8:await process_frame
	menu.choose(Profile.Cup.NAMES[0])
	for j in 12:await process_frame
	phase("pick")
	menu.choose(Course.NAMES[id])
	await scene_changed
	var race=current_scene as Race
	if not race or race.course.id!=id or not race.intro or race.drivers[0].model!=16:
		push_error("Loading course")
		await Profile.close_game(self,1)
		return
	await RenderingServer.frame_post_draw
	phase("intro")
	for j in 48: await process_frame
	race.skip_intro()
	for j in 48: await process_frame
	phase("grid")
	race.action("Back to Menu")
	await scene_changed
	for j in 12: await process_frame
	phase("returned")
	print("BOOT OK ",Course.NAMES[id]," quality ",Profile.settings.quality," display ",root.size)
	await Profile.close_game(self)
