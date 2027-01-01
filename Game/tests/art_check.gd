extends SceneTree
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Stage = preload("res://race/stage.gd")
const Vehicle = preload("res://race/vehicle.gd")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	var dir := ProjectSettings.globalize_path("res://../Build/Previews")
	DirAccess.make_dir_recursive_absolute(dir)
	for id in 3:
		var course := Course.new(id)
		var stage := Stage.new()
		root.add_child(stage)
		stage.build(course,2)
		var camera := Camera3D.new()
		stage.add_child(camera)
		camera.fov = 63
		var shots: Array = [[0,276,521,819,1514,2221,2975],[0,315,404,660,1134,1360,1535,1700,2120],[0,216,460,1034,1220,1520,1638,1852,2170,2288,2380,2803,3188]][id]
		var rig := Vehicle.new()
		stage.add_child(rig)
		rig.build(id)
		if id==1: print("Jet fans: ",stage.rotors.size())
		for d in shots:
			stage.advance(.23)
			var frame := course.frame_at(d)
			rig.transform = frame
			camera.position = frame * Vector3(0,3.37,8.4)
			camera.look_at(course.frame_at(d+14).origin+frame.basis.y*1.12,frame.basis.y)
			for i in 3: await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.save_jpg(dir.path_join("stage%d-%d.jpg"%[id,d]),.95)
		stage.queue_free()
		await process_frame
	await Profile.close_game(self)
