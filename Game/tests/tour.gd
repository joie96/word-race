extends SceneTree
## Inspect the real introduction on each track. One full-size photo at a time.
const Race = preload("res://race/race.gd")
const Course = preload("res://race/course.gd")
const Profile = preload("res://core/profile.gd")
var folder := ProjectSettings.globalize_path("res://../Build/Previews")


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	run.call_deferred()


func run() -> void:
	root.mode = Window.MODE_WINDOWED
	var args := OS.get_cmdline_user_args()
	if "--clips" in args:
		folder=ProjectSettings.globalize_path("res://../Build/Review320")
		root.size=Vector2i(1280,720)
	DirAccess.make_dir_recursive_absolute(folder)
	var ids := []
	var studies := {}
	for arg in args:
		if arg.is_valid_int(): ids.append(arg.to_int())
		if arg.begins_with("--study="):
			var items:=arg.trim_prefix("--study=").split(",")
			var track:=int(items[0])
			ids.append(track)
			studies[track]=[]
			for moment in items.slice(1):
				if moment.is_valid_int() and int(moment)>=0 and int(moment)<600:studies[track].append(int(moment))
	if ids.is_empty(): ids = range(Course.NAMES.size())
	Profile.mode = Profile.QUICK
	for id in ids:
		Profile.track = id
		var scene := Race.new()
		root.add_child(scene)
		scene.set_physics_process(false)
		scene.start_intro()
		if args.has("--clean"): scene.intro.hide()
		var marks: Array = [50,150,250,350,450,550] if "--clips" in args else [5,25,50,75,95]
		if "--ramp" in args:
			marks=[205,225,250,275,295]
			print("Flyby ",scene.director.stations," ",scene.director.ceiling)
		if studies.has(id):marks=studies[id]
		for t in marks:
			scene.intro_time = t*.01*Race.INTRO_SECONDS
			scene._intro_camera()
			for i in 5:
				scene.props.advance(.024)
				scene.stage.advance(.024)
				await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			var name := "tour-%d-%d.jpg"%[id,t]
			if img.save_jpg(folder.path_join(name),.983)!=OK:
				await Profile.close_game(self,1)
				return
		print("Tour ",Course.ALL_NAMES[id])
		scene.queue_free()
		await process_frame
		await process_frame
	await Profile.close_game(self)
