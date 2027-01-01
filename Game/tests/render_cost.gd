extends SceneTree
## Same four cameras and view. Toggle one feature at a time to locate the
## highest render costs with the current GPU and rendering driver.
const Profile = preload("res://core/profile.gd")
const Race = preload("res://race/race.gd")
var scene: Race
var views: Array = []
var fixed_step := 1./60.


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.settings.quality = 2
	Profile.players = 4
	Profile.mode = Profile.MULTI
	Profile.track = 14
	run.call_deferred()


func sample(tag: String) -> void:
	var readings := PackedFloat32Array()
	var gpu := 0.
	var cpu := 0.
	var start := Time.get_ticks_usec()
	for i in 115:
		if tag.begins_with("racing"):
			scene._physics_process(fixed_step*.5)
			scene._physics_process(fixed_step*.5)
		else:
			scene.stage.advance(fixed_step)
			scene.props.advance(fixed_step)
			if tag=="animate":
				for d in scene.drivers: d.draw_vehicle(fixed_step)
			if tag=="HUD" or tag=="text":
				for hud in scene.huds: hud.queue_redraw()
		await process_frame
		var now := Time.get_ticks_usec()
		if i>=25:
			readings.append((now-start)*.001)
			for view in views:
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(view)
				cpu += RenderingServer.viewport_get_measured_render_time_cpu(view)
		start = now
	readings.sort()
	print("%-15s %4.1f ms GPU %4.1f CPU %4.1f calls %d prim %.2fM"%[tag,readings[45],gpu/90.,cpu/90.,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)*1e-6])


func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920,1080)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	scene = Race.new()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.input_enabled = false
	scene.countdown = -2
	for d in scene.drivers:
		d.input.gas = 1.
	for i in 338: scene._physics_process(fixed_step*.5)
	for c in scene.cameras:
		if RenderingServer.has_method("viewport_set_measure_render_time"):
			views.append(c.get_viewport().get_viewport_rid())
	for v in views: RenderingServer.viewport_set_measure_render_time(v,true)
	var stage := scene.stage
	var sun := stage.sun
	var world := stage.scenery
	await sample("original")
	await sample("HUD")
	await sample("animate")
	await sample("racing")
	for hud in scene.huds: hud.hide()
	await sample("racing no HUD")
	for hud in scene.huds:
		hud.show()
		# The HUD controls visibility during each redraw. Cull the whole
		# map branch in the renderer while timing the remaining readouts.
		hud.map_base.visibility_layer = 0
	await sample("text")
	await sample("racing no map")
	sun.shadow_enabled = false
	await sample("shadows off")
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = .22
	await sample("2 cascades")
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.light_angular_distance = 1.68
	await sample("4 cascades")
	sun.shadow_enabled = false
	world.hide()
	await sample("no landscape")
	world.show()
	stage.deck.hide()
	await sample("no roads")
	stage.deck.show()
	for d in scene.drivers: d.rig.hide()
	await sample("no cars")
	for d in scene.drivers: d.rig.show()
	for c in scene.cameras: c.get_viewport().scaling_3d_scale = .65
	await sample("scale .65")
	await sample("repeat")
	scene.queue_free()
	await process_frame
	await process_frame
	await Profile.close_game(self)
