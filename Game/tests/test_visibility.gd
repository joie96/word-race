extends SceneTree
## Pixel probe for the actual ring shader and sun cascades. A narrow
## camera lens keeps the footprint constant as distance changes.
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Objects = preload("res://race/objects.gd")
const Stage = preload("res://race/stage.gd")
const Quality = preload("res://core/quality.gd")
var camera := Camera3D.new()
var checks := 0
var bad := 0
var frames := 0


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.settings.quality = 2
	run.call_deferred()


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if ok: return
	if bad<10: push_error(reason)
	bad+=1


func sample(distance: float,span: int) -> float:
	camera.position.z = distance
	camera.fov = rad_to_deg(2.*atan(11.6/distance))
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var center := image.get_size()/2
	var light := 0.
	for y in range(center.y-span,center.y+span,2):
		for x in range(center.x-span,center.x+span,2):
			light += image.get_pixel(x,y).get_luminance()
	frames += 1
	return light/(span*span)


func sweep(label: String,start: float,stop: float,steps: int,span: int) -> void:
	var readings := PackedFloat32Array()
	for i in steps+1:
		readings.append(await sample(lerpf(start,stop,float(i)/steps),span))
	var extent := readings[-1]-readings[0]
	var largest := 0.
	var before := 0.
	var after := 0.
	var count := 0
	var previous := 0.
	var on := false
	for i in readings.size():
		var depth := lerpf(start,stop,float(i)/steps)
		var fraction := (readings[i]-readings[0])/extent if absf(extent)>.0001 else 0.
		if i%10==0 or "--trace" in OS.get_cmdline_user_args(): print(label," %6.1f m signal %.5f transition %.3f"%[depth,readings[i],fraction])
		if fraction>.01 and not on:
			on = true
			before = depth
		if fraction<.99: after = depth
		if fraction>.01 and fraction<.99: count+=1
		largest = maxf(largest,absf(fraction-previous))
		previous = fraction
	var gap := (stop-start)/steps
	print("Fade ",label," starts %.1f ends %.1f (%d steps), largest %.3f per %.2f m"%[before,after,count,largest,gap])
	expect(absf(extent)>.015,label+" visible difference")
	expect(count>steps*.12,label+" continuous fade width")
	expect(largest<.094,label+" maximum transition step")
	if label=="Ring":
		expect(before>=560. and after>=735.,"ring visibility")
		expect(readings[-1]<.001,"ring faded to background")
	if label=="Shadow": expect(before>=260. and after>=400.,"shadow visibility")


func run() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("A rendered viewport is needed for the pixel probe.")
		quit(2)
		return
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(640,480)
	root.add_child(camera)
	camera.far = Quality.horizon(2)
	camera.current = true
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color.BLACK
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	camera.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	camera.cull_mask = 3
	Profile.apply_display(root,1)
	var objects := Objects.new()
	root.add_child(objects)
	objects.build(Course.new(1),1)
	var ring := objects.rings[0]
	ring.reparent(root)
	ring.transform = Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3.ZERO)
	objects.hide()
	for i in 8: await sample(500.,35)
	await sweep("Ring",500.,1050.,550,35)
	ring.hide()
	var stage := Stage.new()
	stage.quality = 2
	root.add_child(stage)
	stage.add_child(stage.sun)
	stage.configure_shadows()
	stage.sun.light_energy = 1.73
	stage.sun.basis = Basis.IDENTITY
	var floor_node := MeshInstance3D.new()
	var floor_mesh := QuadMesh.new()
	floor_mesh.size = Vector2.ONE*42.
	floor_node.mesh = floor_mesh
	floor_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(floor_node)
	var caster := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(7.,7.,1.)
	caster.mesh = box
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	caster.position.z = 2.
	root.add_child(caster)
	for i in 12: await sample(230.,11)
	await sweep("Shadow",230.,462.,232,11)
	objects.queue_free()
	stage.queue_free()
	ring.queue_free()
	await process_frame
	print("Visibility ",frames," frames, ",checks," checks, ",bad," failures")
	quit(int(bad>0))
