extends SceneTree
## Replay the obstructed rays found by test_sight.gd --fine --steering
## and Art/sight.py --steering. Read the actual Vulkan scene depth at
## the centre of the car. Never compare a screenshot montage.
const Course = preload("res://race/course.gd")
const Chase = preload("res://race/chase.gd")
const Objects = preload("res://race/objects.gd")
const Roads = preload("res://world/road_mesh.gd")
const Landscape = preload("res://world/landscape.gd")
const Profile = preload("res://core/profile.gd")
var folder := ProjectSettings.globalize_path("res://../Build/Sight/")
var camera := Chase.new()
var readout := ShaderMaterial.new()
var checks := 0
var bad := 0
var probes := 0
var controls := 0
var untouched := 0


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.settings.quality = 2
	run.call_deferred()


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if ok: return
	if bad<14: push_error(reason)
	bad+=1


func sensor() -> void:
	var probe := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.,2.)
	readout.shader = Shader.new()
	readout.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;
uniform sampler2D measured : hint_depth_texture, repeat_disable, filter_nearest;
uniform float target;
void vertex(){
	POSITION=vec4(VERTEX.xy,1.,1.);
}
void fragment(){
	float sample_z=textureLod(measured,SCREEN_UV,0.).x;
	vec4 view=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,sample_z,1.);
	bool covered=-view.z < (target-.075)*view.w;
	ALBEDO=covered ? vec3(1.,0.,0.) : vec3(0.,1.,0.);
	ALPHA=1.;
}
"""
	readout.render_priority = 127
	quad.material = readout
	probe.mesh = quad
	probe.ignore_occlusion_culling = true
	probe.extra_cull_margin = 30.
	probe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(probe)
	probe.position.z = -1.


func visible_at(marker: Vector3) -> bool:
	readout.set_shader_parameter("target",-camera.to_local(marker).z)
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var pos := Vector2i(camera.unproject_position(marker))
	var p := img.get_pixelv(pos)
	expect(absf(p.g-p.r)>.57,"Invalid depth readback at "+str(pos)+" "+str(p))
	return p.g>p.r


func replay(id: int,rows: Array,paired: bool) -> void:
	if rows.is_empty(): return
	var course := Course.new(id)
	var world := Landscape.new()
	var deck := Roads.new()
	var objects := Objects.new()
	root.add_child(deck)
	deck.build(course,2)
	root.add_child(world)
	world.build(course,2,1)
	root.add_child(objects)
	objects.build(course,1)
	objects.hide()
	var failures := bad
	var cleared := controls
	var order := 0
	for r: Array in rows:
		if r.size()!=21:
			expect(false,"Regenerate angles for "+Course.KEYS[id])
			break
		var marker := Vector3(r[7],r[8],r[9])
		var eye := Vector3(r[10],r[11],r[12])
		var up := Vector3(r[13],r[14],r[15])
		var tail := Vector3(r[16],r[17],r[18])
		camera.transform = Transform3D(Basis(up.cross(tail),up,tail),eye)
		camera.car_depth = float(r[19])
		camera.fov = float(r[20])
		var original := camera.transform
		var views := [camera]
		world.sightline.update(views)
		if paired:
			objects.clear_camera(views,false)
			if not await visible_at(marker): controls+=1
			else: untouched+=1
		objects.clear_camera(views)
		var clear := await visible_at(marker)
		expect(clear,Course.KEYS[id]+" blocked "+str(r.slice(0,7)))
		expect(camera.transform==original,"Mask altered camera")
		probes+=1
		order+=1
	for group in world.sightline.variants:
		var variant: ShaderMaterial = world.sightline.variants[group]
		for key in ["motion","sector","fields","earth","wear","title_panel","nitro_panel"]:
			expect(variant.get_shader_parameter(key)==group.get_shader_parameter(key),"Material copy "+key)
	for j in 6: world.sightline.update([])
	expect(world.sightline.active.is_empty(),"Revert batches")
	print(Course.KEYS[id]," tested ",order," unmasked hits ",controls-cleared," failures ",bad-failures)
	objects.queue_free()
	world.queue_free()
	deck.queue_free()
	await process_frame
	await process_frame


# An obstruction may hide the car under one player's camera but be part
# of the visible road ahead under another. Draw one rail into four live
# views and move the obstruction, then swap the two chase mounts.
func split_probe() -> void:
	var objects := Objects.new()
	root.add_child(objects)
	objects.build(Course.new(1),4)
	objects.hide()
	var rail := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(30.,28.)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/guard.gdshader")
	mat.set_shader_parameter("wear",Roads.WEAR)
	quad.material = mat
	rail.mesh = quad
	root.add_child(rail)
	var screens: Array[SubViewport] = []
	var views: Array[Chase] = []
	# One shared readout quad has to stay inside the viewport cull bounds.
	camera.transform = Transform3D.IDENTITY
	camera.fov = 60.
	for i in 4:
		var screen := SubViewport.new()
		screen.size = Vector2i(128,96)
		screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		screen.msaa_3d = Viewport.MSAA_2X
		root.add_child(screen)
		var cam := Chase.new()
		screen.add_child(cam)
		cam.setup(i)
		cam.position = Vector3(i*.131,0.,0.)
		cam.fov = 60.
		screens.append(screen)
		views.append(cam)
	for arms in [[13.84,7.4,.45,8.05],[7.4,.45,8.05,13.84]]:
		for i in 4:
			views[i].car_depth = arms[i]
		for depth: float in [1.73,5.1,7.55,9.,15.]:
			rail.position.z = -depth
			readout.set_shader_parameter("target",depth+1.)
			objects.clear_camera(views)
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			for i in 4:
				var pos := views[i].unproject_position(Vector3(views[i].position.x,-.159*depth,-depth))
				var img := screens[i].get_texture().get_image()
				var color := img.get_pixelv(Vector2i(pos))
				var expected: bool = depth<arms[i]
				expect(absf(color.r-color.g)>.57 and (color.g>color.r)==expected,
					"Independent rail at %.2f m P%d depth %.2f %s"%[depth,i+1,arms[i],color])
	for viewport in screens: viewport.queue_free()
	objects.queue_free()
	rail.queue_free()
	print("Four cameras, 40 depth samples")
	await process_frame
	await process_frame


func run() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("A rendered viewport is needed for the depth probe.")
		quit(2)
		return
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(320,180)
	root.content_scale_size = Vector2i.ZERO
	root.msaa_3d = Viewport.MSAA_2X
	root.add_child(camera)
	camera.setup(0)
	sensor()
	var args := OS.get_cmdline_user_args()
	var selection := []
	for cmd in args:
		if cmd.is_valid_int(): selection.append(int(cmd))
	var paired := not args.has("--fast")
	await split_probe()
	for id in Course.KEYS.size():
		if args.has("--split-only"): break
		if selection and id not in selection: continue
		var file: String = folder+Course.KEYS[id]+".angles.json"
		if not FileAccess.file_exists(file):
			expect(false,"Run the steering probes first. Missing "+file)
			continue
		var rays: Array = JSON.parse_string(FileAccess.get_file_as_string(file))
		await replay(id,rays,paired)
	if paired and not selection and not args.has("--split-only"):
		expect(controls>probes*.48,"The unmasked controls must include actual obstructions")
	print("Camera line of sight ",probes," tested, ",controls," hidden before, ",untouched," already visible")
	camera.queue_free()
	for i in 8: await process_frame
	print(checks," renderer depth checks, ",bad," failures")
	Profile.close_game(self,int(bad>0))
