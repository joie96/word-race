extends Node
## Measure real render time and 120 Hz gameplay over multiple track sectors.
## --lap runs a complete first lap instead of the short sector test.
const Quality = preload("res://core/quality.gd")
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Race = preload("res://race/race.gd")
const Driver = preload("res://race/driver.gd")
var driving: Race
# Read the output buffer once before collecting timings. With canvas
# stretching the logical size of a WindowTexture can differ from its
# actual image. A later window resize invalidates the run, even if the
# desktop restores the old size before a lap ends.
var requested_size := Vector2i.ZERO
var changed_size := Vector2i.ZERO


func note_resize() -> void:
	var actual := get_tree().root.size
	if actual!=requested_size: changed_size=actual


func output_ok() -> bool:
	if changed_size==Vector2i.ZERO: return true
	push_error("Benchmark interrupted. Expected %s, got %s"%[requested_size,changed_size])
	return false


func check_buffers(scene: Race) -> bool:
	if not output_ok(): return false
	var win := get_tree().root
	var scale := win.get_stretch_transform().get_scale()
	for i in scene.cameras.size():
		var view := scene.cameras[i].get_viewport()
		var area := Vector2i((scene.huds[i].size*scale).round()).maxi(2)
		if view.size!=area or not is_equal_approx(view.scaling_3d_scale,Quality.render_scale(Profile.settings.quality)):
			push_error("Invalid render target for player %d, expected %s, got %s x %s"%[i+1,area,view.size,view.scaling_3d_scale])
			return false
	return true


func _ready() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.settings.laps = 3
	Profile.laps = 3
	run.call_deferred()


func summarize(samples: PackedFloat32Array) -> String:
	samples.sort()
	var sum := 0.
	for value in samples: sum+=value
	return "%.1f FPS, p50 %.1f ms, p95 %.1f ms, p99 %.1f ms" % [1000.*samples.size()/maxf(sum,.01),samples[samples.size()/2],samples[int(samples.size()*.95)],samples[int(samples.size()*.99)]]


func grid(scene: Race, start: float) -> void:
	# Initialise the relevant road AND its physical rate. Inserting a driver
	# directly above a jump with zero takeoff velocity would stall the flight.
	for d in scene.drivers:
		d.distance = fposmod(scene.course.length_m*start+d.slot*7.7,scene.course.length_m)
		d.previous_distance = d.distance
		d.road_id = scene.course.resolve(d.distance).id
		d.previous_road = -1
		d.speed = 74.
		d.flight = scene.course.flight(d.distance,d.road_id)
		d.air_rate = d.speed
		d.air_time = d.road().length/d.speed
		d.lane = -3.1 if d.slot%2==0 else 3.1
		d.lateral_speed = 0.
		d.impact_slip = 0.
		d.impact_yaw = 0.
		d.impact_spin = 0.
		d.impact_turn = 0.
		d.turn_kick = 0.
		d.side_kick = 0.
		d.field_contact = null
		d.heading = 0.
		d.stunt = 0
		d.air.reset()
		d.jump.reset()
		d.crest.reset(0.)
		d.landed = 0.
		d.missed_time = 0.
		d.fall_clearance = 0.
		d.reentry = 0.
		d.rollout = 0.
		d.rig.show()
		if d.flight>=0.:
			var edge := d.road()
			d.launch_long = edge.height>0.
			d.lip_speed = d.speed
			d.air_pace = d.speed
			d.air.launch(edge.frames[0].basis,d.mass,d.speed,d.speed,0.,0.,d.launch_long)
		d.input.gas = 1.
		d.input.steer = 0.
		d.draw_vehicle(1./120.)
	for i in scene.cameras.size(): scene.cameras[i].follow(scene.drivers[i],0.,true)


func pipeline_counts() -> Vector4i:
	return Vector4i(
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW))


# A full lap uses the normal game clock and the interpolated follow cameras.
# Ask the same controller as the opponents for pedal and stick inputs at
# 120 Hz. Keep player rigs, collisions, HUD and effects in their normal mode.
func _physics_process(dt: float) -> void:
	if not driving or driving.countdown>0.: return
	for i in Profile.players:
		driving.drivers[i].think(dt,driving.elapsed,driving.drivers)


func lap(scene: Race, loading: int, built: int, metrics: bool) -> bool:
	var id := scene.course.track_id
	var count := Profile.players
	var player := scene.drivers[0]
	var times := PackedFloat32Array()
	var peak := Vector2i.ZERO
	var cpu := 0.
	var gpu := 0.
	var late := 0
	var stalls := 0
	var worst := 0.
	var station := 0.
	var edge := 0
	# All frames contribute to the interval sums, even after the bounded
	# list of individual events fills up. Bin by player one's course meter.
	var samples := PackedInt32Array()
	var wall_usec := PackedInt64Array()
	var cpu_ms := PackedFloat64Array()
	var gpu_ms := PackedFloat64Array()
	var peak_usec := PackedInt64Array()
	var middle := PackedFloat64Array()
	var branch := PackedInt32Array()
	var bins := ceili(scene.course.length_m/100.) if metrics else 0
	samples.resize(bins)
	wall_usec.resize(bins)
	cpu_ms.resize(bins)
	gpu_ms.resize(bins)
	peak_usec.resize(bins)
	middle.resize(bins)
	middle.fill(INF)
	branch.resize(bins)
	driving = scene
	while scene.countdown>0.: await get_tree().process_frame
	var start := Time.get_ticks_usec()
	var compiled := pipeline_counts()
	var recent := compiled
	var events := PackedStringArray()
	var timer := start
	while player.lap==1:
		await get_tree().process_frame
		if not output_ok():
			driving = null
			return false
		var now := Time.get_ticks_usec()
		var usec := now-timer
		var elapsed := float(usec)*.001
		timer = now
		times.append(elapsed)
		peak.x = maxi(peak.x,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		peak.y = maxi(peak.y,int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		if elapsed>1000./60.: late += 1
		if elapsed>1000./30.: stalls += 1
		if elapsed>worst:
			worst = elapsed
			station = player.distance
			edge = player.road_id
		if metrics:
			var cpu_frame := 0.
			var gpu_frame := 0.
			for cam in scene.cameras:
				var rid := cam.get_viewport().get_viewport_rid()
				cpu_frame += RenderingServer.viewport_get_measured_render_time_cpu(rid)
				gpu_frame += RenderingServer.viewport_get_measured_render_time_gpu(rid)
			cpu += cpu_frame
			gpu += gpu_frame
			# Starts behind the line belong to the first bin. A finish
			# crossing has already wrapped the position to the next lap.
			var bin := clampi(floori(player.distance*.01),0,bins-1) if player.lap==1 else bins-1
			samples[bin] += 1
			wall_usec[bin] += usec
			cpu_ms[bin] += cpu_frame
			gpu_ms[bin] += gpu_frame
			peak_usec[bin] = maxi(peak_usec[bin],usec)
			# Select an actual pose on the route taken, including forks.
			var target := bin*100.+minf(50.,(scene.course.length_m-bin*100.)*.5)
			if absf(player.distance-target)<absf(middle[bin]-target):
				middle[bin] = player.distance
				branch[bin] = player.road_id
			# Reading the GPU counters may trail the presented frame. Record
			# individual events in memory and flush after timing the lap.
			var pipelines := pipeline_counts()
			if (elapsed>20. or gpu_frame>20. or pipelines!=recent) and events.size()<256:
				events.append("frame %d %.1f m road %d   wall %.3f cpu %.3f gpu %.3f pipelines %s"%[
					times.size(),player.distance,player.road_id,elapsed,cpu_frame,gpu_frame,pipelines-recent])
			recent = pipelines
		if scene.elapsed>240. or now-start>360000000:
			push_error("Lap timed out on course %d at %.1f m" % [id,player.distance])
			driving = null
			return false
	driving = null
	print("course ",id," views ",count,"  ",summarize(times),"  draw calls ",peak.x," tris ",peak.y)
	print("lap %d views %d   %d frames in %.3f ms, %.3f s game time, >16.67 ms %d >33.33 ms %d"%[
		id,count,times.size(),(timer-start)*.001,player.last_lap,late,stalls])
	if metrics:
		print("setup %d views %d   build %.1f ms grid %.1f ms VRAM %.1f MiB"%[id,count,
			(built-loading)*.001,(start-built)*.001,Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.])
		print("lap render cpu %.3f gpu %.3f ms"%[cpu/times.size(),gpu/times.size()])
		for i in bins:
			if samples[i]>0:
				print("stretch %d views %d from %d m  %d frames in %.3f ms cpu %.3f gpu %.3f max %.3f near %.3f road %d"%[
					id,count,i*100,samples[i],wall_usec[i]*.001,cpu_ms[i],gpu_ms[i],peak_usec[i]*.001,middle[i],branch[i]])
		for event in events: print(event)
		print("worst frame %.2f ms at %.1f m road %d, new pipelines (canvas/mesh/surface/draw) "%[worst,station,edge],pipeline_counts()-compiled)
	return true


func run() -> void:
	var root := get_tree().root
	root.mode = Window.MODE_WINDOWED
	var args := OS.get_cmdline_user_args()
	requested_size = Vector2i(3440,1350) if "--wide" in args else Vector2i(1920,1080)
	if "--4k" in args: requested_size = Vector2i(3840,2160)
	root.size = requested_size
	Profile.settings.vertical = int("--vertical" in args)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	Profile.settings.quality = 0 if "--low" in args else (1 if "--medium" in args else 2)
	var tracks := Course.Tour.ACTIVE.duplicate() if "--tour" in args else range(Course.NAMES.size())
	var views := [1,4]
	var metrics := "--timings" in args
	var full := "--lap" in args
	set_physics_process(full)
	if full: Profile.difficulty = 0 if "--easy" in args else 1
	for arg in args:
		if arg.begins_with("--views="):
			views = []
			for part in arg.substr(8).split(","):
				if part.is_valid_int() and int(part) in [1,2,3,4]: views.append(int(part))
		if arg.begins_with("--render="):
			for field in arg.substr(9).split(","):
				var entry := field.get_slice(":",0)
				var index := Quality.KEYS.find(entry)
				if index>=0: Quality.custom[entry] = clampi(int(field.get_slice(":",1)),0,Quality.VALUES[index].size()-1)
		if arg.begins_with("--only="):
			tracks.clear()
			for part in arg.substr(7).split(","):
				if part.is_valid_int() and int(part) in Course.Tour.ACTIVE: tracks.append(int(part))
	if tracks.is_empty() or views.is_empty():
		push_error("No tracks or views selected for this benchmark")
		await Profile.close_game(get_tree(),1)
		return
	await get_tree().process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var buffer := root.get_texture().get_image()
		if not buffer or buffer.get_size()!=requested_size or root.size!=requested_size:
			push_error("Benchmark output %s is unavailable"%requested_size)
			await Profile.close_game(get_tree(),1)
			return
		print("Output verified ",buffer.get_size()," two-player ", "vertical" if Profile.settings.vertical else "horizontal")
		root.size_changed.connect(note_resize)
	print("Resolution ",root.size," quality ",Profile.settings.quality, " VSync mode ", DisplayServer.window_get_vsync_mode())
	var samples := 30 if "--quick" in args else 60
	if metrics:
		print("Options ",Quality.custom)
		if not full: print("Measured frames per track ",6*samples)
	for count in views:
		for id in tracks:
			Profile.players = count
			Profile.mode = Profile.QUICK if count==1 else Profile.MULTI
			Profile.track = id
			var loading := Time.get_ticks_usec()
			var scene := preload("res://race/race.tscn").instantiate() as Race
			add_child(scene)
			scene.set_physics_process(full)
			scene.input_enabled = false
			scene.skip_intro()
			if not full: scene.countdown = -2
			var built := Time.get_ticks_usec()
			if not check_buffers(scene):
				await Profile.close_game(get_tree(),1)
				return
			if id == tracks[0]:
				var view := scene.cameras[0].get_viewport()
				print("Render extent ", view.size, " x ", view.scaling_3d_scale, " MSAA ", view.msaa_3d, " views ", count)
				print("Sun atlas ", Quality.shadow_pixels(Profile.settings.quality,count), " shadow range ",Quality.shadow_distance(Profile.settings.quality), " AA ", view.screen_space_aa)
			var times := PackedFloat32Array()
			var peak_draw := 0
			var peak_tris := 0
			var cpu := 0.
			var gpu := 0.
			var sim := 0.
			if metrics:
				for cam in scene.cameras:
					RenderingServer.viewport_set_measure_render_time(cam.get_viewport().get_viewport_rid(),true)
			if full:
				var ok := await lap(scene,loading,built,metrics)
				scene.queue_free()
				await get_tree().process_frame
				await get_tree().process_frame
				if not ok:
					await Profile.close_game(get_tree(),1)
					return
				continue
			var worst := 0.
			var slowest := Vector2i.ZERO
			var compiled := Vector4i.ZERO
			var timer := Time.get_ticks_usec()
			for stage in 7:
				grid(scene,[.0,.042,.208,.337,.543,.704,.883][stage])
				for i in samples+8:
					var start := Time.get_ticks_usec()
					for tick in 2: scene._physics_process(1./120)
					if metrics and i>=8 and stage>0: sim += float(Time.get_ticks_usec()-start)*.001
					await get_tree().process_frame
					var now := Time.get_ticks_usec()
					if i>=8 and stage>0:
						var elapsed := float(now-timer)*.001
						times.append(elapsed)
						if elapsed>worst:
							worst = elapsed
							slowest = Vector2i(stage,i)
						if metrics:
							for cam in scene.cameras:
								var rid := cam.get_viewport().get_viewport_rid()
								cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
								gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
						peak_draw = maxi(peak_draw,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
						peak_tris = maxi(peak_tris,int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
					timer = now
					# Count only pipelines compiled on the measured portion. Never
					# exclude the slow frames themselves from the mean or the tails.
					if metrics and stage==0 and i==samples+7:
						compiled = pipeline_counts()
						print("setup %d views %d   build %.1f ms grid %.1f ms VRAM %.1f MiB"%[id,count,
							(built-loading)*.001,(now-built)*.001,
							Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.])
			if not check_buffers(scene):
				await Profile.close_game(get_tree(),1)
				return
			print("course ",id," views ",count,"  ",summarize(times),"  draw calls ",peak_draw," tris ",peak_tris)
			if metrics:
				print("timings %d views %d   simulation %.3f cpu %.3f gpu %.3f ms"%[id,count,sim/times.size(),cpu/times.size(),gpu/times.size()])
				print("worst frame %.2f ms at sector %d frame %d, new pipelines (canvas/mesh/surface/draw) "%[worst,slowest.x,slowest.y],pipeline_counts()-compiled)
			scene.queue_free()
			await get_tree().process_frame
			await get_tree().process_frame
	if metrics: print("Benchmark complete, releasing renderer at ",Time.get_ticks_msec())
	await Profile.close_game(get_tree())
