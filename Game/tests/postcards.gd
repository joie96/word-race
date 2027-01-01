extends SceneTree
## A separate full-resolution location photograph for every race menu.
const Quality = preload("res://core/quality.gd")
const Field = preload("res://world/radiance.gd")
const Course = preload("res://race/course.gd")
const Stage = preload("res://race/stage.gd")
const Profile = preload("res://core/profile.gd")
const Props = preload("res://race/objects.gd")
const Flyby = preload("res://race/flyby.gd")


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	run.call_deferred()


func run() -> void:
	# Rebuild only the atlas thumbnails from the approved in-game photographs.
	if "--atlas-existing" in OS.get_cmdline_user_args():
		var saved := 0
		for id in Course.Tour.ACTIVE:
			var image := Image.new()
			var jpg := FileAccess.get_file_as_bytes("res://assets/Tracks/preview%d.jpg"%id)
			if image.load_jpg_from_buffer(jpg)!=OK: break
			image.resize(960,540,Image.INTERPOLATE_LANCZOS)
			var small := ProjectSettings.globalize_path("res://../Build/Review320/view-%d.jpg"%id)
			if image.save_jpg(small,.937)!=OK: break
			saved+=1
		print("Atlas photographs ",saved," / ",Course.Tour.ACTIVE.size())
		await Profile.close_game(self,int(saved!=Course.Tour.ACTIVE.size()))
		return
	root.mode = Window.MODE_WINDOWED
	var proof := "--inspect" in OS.get_cmdline_user_args()
	var resolution := Vector2i(1600,900) if proof else Vector2i(3840,2160)
	if proof and "--thumb" in OS.get_cmdline_user_args():resolution=Vector2i(960,540)
	root.size = resolution
	Profile.settings.quality = 2
	Quality.restore()
	Quality.custom.lod = 4
	Quality.custom.textures = 4
	Quality.custom.filter = 5
	Quality.custom.edges = 4
	Profile.apply_display(root)
	var ids := []
	for arg in OS.get_cmdline_user_args():
		if arg.is_valid_int(): ids.append(arg.to_int())
	if ids.is_empty():ids.assign(Course.Tour.ACTIVE)
	for id in ids:
		var course := Course.new(id)
		var stage := Stage.new()
		root.add_child(stage)
		stage.build(course,2)
		var field := Field.new()
		if field.read(course): field.bind_track([stage.deck.surface,stage.deck.glass])
		var props := Props.new()
		stage.add_child(props)
		props.build(course,1)
		var cam := Camera3D.new()
		stage.add_child(cam)
		cam.fov = 52
		cam.current = true
		stage.observe(cam)
		Flyby.shot(cam,course,Flyby.STILLS[id] if id<Course.Tour.FIRST else .49)
		if id==Flyby.AMBUSH:
			# This still has no cars to target. Pose the jaw just before the
			# bite, without feeding preview cameras into the driver search.
			var animal := stage.scenery.hunter
			animal.elapsed = -.55
			animal.animate(stage.elapsed,1.)
		for i in 12:
			stage.advance(1./60.)
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		print("Postcard ",course.track_id," ",image.get_size())
		var path := "res://assets/Tracks/preview%d.jpg"%id
		if proof: path="res://../Build/Review320/view-%d.jpg"%id
		if image.get_size()!=resolution or image.save_jpg(ProjectSettings.globalize_path(path),.972 if proof else .992)!=OK:
			await Profile.close_game(self,1)
			return
		# Offline atlas images share the exact same frame as the 4K menu.
		if not proof and "--atlas" in OS.get_cmdline_user_args():
			image.resize(960,540,Image.INTERPOLATE_LANCZOS)
			var small := ProjectSettings.globalize_path("res://../Build/Review320/view-%d.jpg"%id)
			if image.save_jpg(small,.937)!=OK:
				push_error("Missing tour image "+str(id))
				await Profile.close_game(self,1)
				return
		stage.queue_free()
		await process_frame
	await Profile.close_game(self)
