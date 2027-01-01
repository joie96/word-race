extends SceneTree
## Capture individual rendered game views for visual review. Accepts a list of
## course, car, and metre markers. Negative markers select a phase in a jump. @id also accepts the short route.
const Profile = preload("res://core/profile.gd")
const Race = preload("res://race/race.gd")
var folder := ProjectSettings.globalize_path("res://../Build/Previews")


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	run.call_deferred()


# Change only the projected LOD threshold at a stationary viewpoint.
# The duplicate render at each end is a noise floor for moving particles.
# Emit low-pass matched, raw inspection frames. No gallery or montage.
func probe_steps(game: Race,fn: String,scope: String) -> void:
	var file:=FileAccess.open(folder.path_join(scope+"-"+fn.get_basename()+".frames"),FileAccess.WRITE)
	if not file:
		push_error("Cannot record LOD sweep for "+fn)
		await Profile.close_game(self,1)
		return
	var factors:=[.81,.81,.843,.877,.912,.948,.986,1.025,1.066,1.109,1.154,1.2,1.248,1.248]
	var view:=game.cameras[0].get_viewport()
	var normal:=view.mesh_lod_threshold
	if scope.begins_with("ultra"):normal*=.4
	if scope.begins_with("split"):normal*=1.53
	# Occlusion of a distant item can settle several frames after a camera
	# cut. For cross-viewport checks keep the new pose, then sweep P1 or
	# record a control sequence with its threshold held constant.
	var controls:=OS.get_cmdline_user_args()
	if "--settle" in controls:
		for k in 18:
			game.props.clear_camera(game.cameras)
			await process_frame
			await RenderingServer.frame_post_draw
	for factor:float in factors:
		view.mesh_lod_threshold=normal*(1. if "--hold" in controls else factor)
		game.props.clear_camera(game.cameras)
		await process_frame
		await RenderingServer.frame_post_draw
		var shot:=root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		# Bilinear 2:1 averages all source pixels. At 5:1 it would sample
		# only one in 25 and make the LOD coverage masks look discontinuous.
		if shot.get_width()>1536:
			shot.generate_mipmaps()
			shot.resize(768,432,Image.INTERPOLATE_TRILINEAR)
			shot.clear_mipmaps()
		else:
			shot.resize(768,432,Image.INTERPOLATE_BILINEAR)
		file.store_buffer(shot.get_data())
	file.close()
	view.mesh_lod_threshold=normal
	game.props.clear_camera(game.cameras)


# At a fixed pose report projected boundaries for QA. An indirect change
# (e.g. a distant shadow caster) can affect a patch outside its own box.
func trace_lods(game: Race,view_name: String) -> void:
	var cam:=game.cameras[0]
	var lens:=game.stage.scenery.LeafLevels.lens(cam)
	var eye:=cam.global_position
	var forms:={}
	for body:GeometryInstance3D in game.stage.scenery.find_children("*","GeometryInstance3D",true,false):
		if not body.visible or body.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:continue
		var mesh:Mesh=null
		if body is MultiMeshInstance3D:
			mesh=body.multimesh.mesh if body.multimesh else null
		elif body is MeshInstance3D:mesh=body.mesh
		if not mesh is ArrayMesh:continue
		if not forms.has(mesh):
			var cuts:=[]
			for layer:Dictionary in mesh.get("_surfaces"):
				var levels:Array=layer.get("lods",[])
				for ix in range(0,levels.size(),2):
					cuts.append(levels[ix])
			forms[mesh]=cuts
		if forms[mesh].is_empty(): continue
		var box:=body.custom_aabb
		if not box.has_volume():box=body.get_aabb()
		box=body.global_transform*box
		var dist:=eye.distance_to(eye.clamp(box.position,box.end))
		if dist<.003:continue
		if body.visibility_range_end and dist>body.visibility_range_end:continue
		var gain:=lens.w*body.lod_bias*body.global_basis.get_scale().abs()[body.global_basis.get_scale().abs().max_axis_index()]
		var changes:=[]
		for edge:float in forms[mesh]:
			var factor:=gain*edge/dist
			if factor>=.65 and factor<1.6:changes.append(snappedf(factor,.0001))
		if changes.is_empty():continue
		var rect:=Rect2(cam.unproject_position(box.get_center()),Vector2.ZERO)
		var behind:=true
		for i in 8:
			var p:=box.get_endpoint(i)
			if not cam.is_position_behind(p):behind=false
			rect=rect.expand(cam.unproject_position(p))
		if behind and dist>480.:continue
		var what:=mesh.resource_name if str(body.name).begins_with("@") else str(body.name)
		if mesh.has_meta("specimen"):what=mesh.get_meta("specimen").name+"."+mesh.get_meta("specimen").slot
		var coords:=PackedInt32Array()
		for q in [rect.position,rect.end]:coords.append_array([int(.5*q.x),int(.5*q.y)])
		print("LVL ",JSON.stringify([view_name,what,dist,coords,changes,mesh.has_meta("overlap")]))


func run() -> void:
	root.mode = Window.MODE_WINDOWED
	var args := OS.get_cmdline_user_args()
	var survey := ""
	for arg in args:
		if arg in ["--before","--after","--study","--uhd"]:
			survey=arg.substr(2)+"-"
			folder=ProjectSettings.globalize_path("res://../Build/Review320")
			root.size=Vector2i(3840,2160) if arg=="--uhd" else Vector2i(1536,864)
			root.content_scale_size=Vector2i(1280,720)
	DirAccess.make_dir_recursive_absolute(folder)
	var clean := args.has("--clean")
	var people := 4 if args.has("--multi") else (2 if args.has("--two") else 1)
	if args.has("--vertical"):Profile.settings.vertical=true
	var scope:=""
	for opt in args:
		if opt.begins_with("--lod="):scope=opt.trim_prefix("--lod=")
	if scope!="":
		if not scope.is_valid_identifier() or survey=="":
			push_error("Choose a capture label and --study, --uhd, --before or --after")
			await Profile.close_game(self,1)
			return
		Engine.time_scale=.00001
	if args.has("--levels"): Profile.steering.assign([0,1,2,3])
	Profile.settings.quality = 0 if args.has("--low") else 2
	for spec in args:
		if spec.begins_with("--"): continue
		var vals := spec.split(",")
		if vals.size()<3: continue
		Profile.track = int(vals[0])
		Profile.players = people
		Profile.mode = Profile.MULTI if people>1 else (Profile.TRIAL if args.has("--solo") else Profile.QUICK)
		Profile.cars[0] = int(vals[1])
		var game := Race.new()
		var start := Time.get_ticks_msec()
		root.add_child(game)
		game.set_physics_process(false)
		print("Build ",Profile.track," ",Time.get_ticks_msec()-start,"ms")
		for camera in game.cameras: camera.mode = 2 if args.has("--hood") else (1 if args.has("--far") else 0)
		for h in game.huds: h.visible = not clean
		for j in range(2,vals.size()):
			var mark := vals[j].split("@")
			var grid := mark[0].begins_with("grid")
			var n := 0. if grid else float(mark[0])
			var count := 2. if not grid or mark[0]=="grid" else float(mark[0].trim_prefix("grid"))
			var branch := int(mark[1]) if mark.size()>1 else -1
			for d in game.drivers:
				d.rig.visible = true
				d.flight = -1.
				d.stunt = 0
				d.air.reset()
				d.speed = 67.
				d.surge = 12. if args.has("--charge") else 0.
				d.input.look_back = args.has("--rear")
				d.input.using_pad = args.has("--pad") or (args.has("--mixed") and d.slot%2==1)
				d.travel = .53
				d.flight = -1
				d.road_id = branch
				d.distance = n + d.slot*8.6
				d.lane = [0.,4.,-4.,-1.,4.7,-5.7][d.slot]
				if n<0 and game.course.jumps.size():
					var e := game.course.jumps[0]
					if branch>=0 and branch<game.course.roads.size() and game.course.roads[branch].height!=0.:
						e = game.course.roads[branch]
					var phase := clampf(-n*.01,.01,.95)
					d.distance = e.at(e.length*phase)
					d.road_id = e.id
					d.rig.visible = d.slot<people
					d.lane = 0.
					d.stunt = 1
					d.air.launch(e.frames[0].basis,d.mass,88.,73.,0.,0.,e.height>0.)
					d.air.rotation = Quaternion(Vector3.FORWARD,TAU*phase)
					d.air_time = e.length/77.
					d.flight = phase
					d.sequence.start(d.slot+1,game.course.id,d.slot)
					if args.has("--help-flight"): d.stunt=0
					for i in 19:
						var t := maxf(.001,phase-(18-i)/60./d.air_time)
						d.rig.transform = d.body_frame()
						d.rig.stunt_effects(1./60.,e.sample(e.length*t),t,0.,0.,e.height>0.,0.,false,d.air_time)
				elif grid:
					d.start_position(Profile.mode==Profile.TRIAL)
					d.speed = 0.
				d.road_id = d.road().id
				d.flight = game.course.flight(d.distance,d.road_id)
				if d.flight>=0.: d.air_time = d.road().length/d.speed
				if args.has("--wrong") and d.slot%2==0:
					d.heading=PI
					d.traversal.wrong_way=true
				d.draw_vehicle(1./60.)
			for i in people:
				var cam := game.cameras[i]
				cam.follow(game.drivers[i],0.,true)
				if args.has("--rays"):
					var data := PackedFloat32Array()
					data.append_array(PackedVector3Array([cam.global_position,cam.global_basis.x,cam.global_basis.y,-cam.global_basis.z]).to_byte_array().to_float32_array())
					data.append(cam.fov)
					print("RAY ",game.course.ALL_KEYS[Profile.track],"-",vals[j]," ",JSON.stringify(Array(data)))
				game.huds[i].countdown = count if grid else -1.
				game.huds[i].elapsed = absf(n)/70.
				game.huds[i].queue_redraw()
			if args.has("--hunt") and game.stage.scenery.hunter:
				var animal=game.stage.scenery.hunter
				animal.survey(game.stage.elapsed,game.drivers[0],game.drivers)
				print("Theropod ",animal.last," gape ",animal.mouth," strike ",animal.lunge)
			if args.has("--pause"):
				game.elapsed = absf(n)/70.
				game.pause_race()
			for i in 6:
				game.stage.advance(.016)
				if args.has("--hunt") and game.stage.scenery.hunter: game.stage.scenery.hunter.survey(game.stage.elapsed,game.drivers[0],game.drivers)
				game.props.advance(.016)
				await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			var fn := "check-%s-%s-%s.jpg"%[vals[0],vals[1],vals[j]]
			if args.has("--pad"): fn="pad-"+fn
			if args.has("--mixed"): fn="inputs-"+fn
			if args.has("--pause"): fn="pause-%d-"%people+fn
			if args.has("--wrong"):fn="wrong-"+str(people)+"-"+fn
			fn=survey+fn
			if args.has("--inspect"):trace_lods(game,fn)
			if scope!="":await probe_steps(game,fn,scope)
			if survey=="uhd-" and (img.get_size()!=Vector2i(3840,2160) or not is_equal_approx(game.cameras[0].get_viewport().scaling_3d_scale,1.)):
				push_error("Native 4K output unavailable for "+fn)
				await Profile.close_game(self,1)
				return
			if img.save_jpg(folder.path_join(fn),.953 if survey=="uhd-" else .989)!=OK:
				push_error("Cannot save "+fn)
				await Profile.close_game(self,1)
				return
			print(fn," ",int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))," calls  ",int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), " triangles")
		game.queue_free()
		await process_frame
		await process_frame
		print("World released ",Profile.track)
	# Flush the final readback before destroying the window. There may still
	# be resources queued on the rendering thread after the scene has gone.
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	print("All views complete")
	Profile.close_game(self)


func _finalize() -> void:
	print_verbose("View capture closed")
