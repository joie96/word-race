extends SceneTree
## Make individual showroom renders for the optional offline unlock guide.
## Use render_windows.py and pass -- --test --silent --photos <workspace-dir>.
const P = preload("res://core/profile.gd")
const Showroom = preload("res://menu/showroom.gd")


func _initialize() -> void:
	P.loaded=true
	P.testing=true
	run.call_deferred()


func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not "--photos" in args or DisplayServer.get_name()=="headless":
		quit(2)
		return
	var folder:=args[args.find("--photos")+1]
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		quit(1)
		return
	root.mode=Window.MODE_WINDOWED
	var studio:=Showroom.new()
	root.add_child(studio)
	studio.set_process(false)
	root.gui_disable_input=true
	root.msaa_3d=Viewport.MSAA_4X
	root.scaling_3d_mode=Viewport.SCALING_3D_MODE_BILINEAR
	root.scaling_3d_scale=2.
	root.size=Vector2i(1152,648)
	var done:=0
	var selected:=args.slice(args.find("--cars")+1) if "--cars" in args else PackedStringArray()
	for model in P.Fleet.ORDER:
		if not selected.is_empty() and not str(model) in selected:continue
		studio.show_car(model)
		studio.camera.h_offset=0.
		# The guide uses the full width for one car at a time.
		studio.camera.fov=31.1
		for slot in P.Designs.COUNT:
			var yaw:=P.Designs.view_angle(model,slot)
			# Show the factory colour from the same angle as the original.
			# Each kit has its own angle based on which parts changed.
			studio.turntable.rotation.y=yaw
			studio.current.set_paint(slot)
			for i in 6:await process_frame
			await RenderingServer.frame_post_draw
			var img:=root.get_texture().get_image()
			var bytes:=img.save_webp_to_buffer(true,.915)
			var key:="%02d-%d.webp"%[P.Fleet.NUMBER[model],slot]
			if img.get_size()!=Vector2i(1152,648) or bytes.size()<10000:
				push_error("Missing or incomplete view "+key+" %s, %d bytes"%[str(img.get_size()),bytes.size()])
				quit(1)
				return
			var file:=FileAccess.open(folder.path_join(key),FileAccess.WRITE)
			if not file:
				quit(1)
				return
			file.store_buffer(bytes)
			file.close()
			done+=1
		print("Studio ",model," ",P.Fleet.NAMES[model])
	print("Studio complete, ",done," individual views.")
	quit(0)
