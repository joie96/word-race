extends SceneTree
## Render one studio photograph per requested car and angle.
const Profile = preload("res://core/profile.gd")
const Showroom = preload("res://menu/showroom.gd")
var folder := ProjectSettings.globalize_path("res://../Build/Previews")


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	run.call_deferred()


func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	var room := Showroom.new()
	Profile.settings.quality = 2
	root.add_child(room)
	room.set_process(false)
	room.camera.h_offset = 0.
	room.camera.fov = 36.
	room.camera.position = Vector3(0,2.88,6.51)
	room.camera.look_at(Vector3(0,.82,0))
	DirAccess.make_dir_recursive_absolute(folder)
	for item in OS.get_cmdline_user_args():
		if item.begins_with("--"): continue
		var vals := item.split(",")
		var car := int(vals[0])
		room.show_car(car)
		for a in range(1,vals.size()):
			var degree := float(vals[a])
			room.turntable.rotation.y = deg_to_rad(degree)
			for i in 6: await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			var dest := "garage-%d-%s.jpg"%[car,vals[a]]
			img.save_jpg(folder.path_join(dest),.986)
			print(dest,"  ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	room.queue_free()
	await process_frame
	Profile.close_game(self)
