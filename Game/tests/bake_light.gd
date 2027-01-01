extends SceneTree
## GPU light bake. Sample the shared world in six directions in memory.
## Store a continuous octahedral lighting function per position. No saved
## screenshots, no UI elements, cars, text overlays or collectible rings.
const Stage = preload("res://race/stage.gd")
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Field = preload("res://world/radiance.gd")
const RES := 192
const SAMPLE := [Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.FORWARD,Vector3.BACK]
var eyes: Array[Camera3D] = []
var views: Array[SubViewport] = []
var rd: RenderingDevice
var shader: RID
var pipeline: RID
var faces: RID
var tile: RID
var group: RID
const PIXELS := Field.BYTES/3
const FACE_BYTES := RES*RES*8


func _initialize() -> void:
	run.call_deferred()


func view(world: World3D,axis: Vector3) -> void:
	var target := SubViewport.new()
	target.size = Vector2i(RES,RES)
	target.world_3d = world
	target.use_hdr_2d = true
	target.render_target_update_mode = SubViewport.UPDATE_DISABLED
	target.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(target)
	var cam := Camera3D.new()
	cam.fov = 90.
	cam.near = .14
	cam.far = 1656.
	cam.basis = Basis.looking_at(axis, Vector3.FORWARD if absf(axis.y)>.9 else Vector3.UP)
	cam.current = true
	target.add_child(cam)
	eyes.append(cam)
	views.append(target)


func prepare() -> bool:
	rd = RenderingServer.create_local_rendering_device()
	if not rd: return false
	var source := RDShaderSource.new()
	source.source_compute = FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://../Art/Environment/prefilter.glsl"))
	var code := rd.shader_compile_spirv_from_source(source)
	if not code.compile_error_compute.is_empty():
		push_error(code.compile_error_compute)
		return false
	shader = rd.shader_create_from_spirv(code)
	pipeline = rd.compute_pipeline_create(shader)
	faces = rd.storage_buffer_create(FACE_BYTES*6)
	tile = rd.storage_buffer_create(PIXELS*4)
	var bindings: Array[RDUniform] = []
	for buffer: RID in [faces,tile]:
		var binding := RDUniform.new()
		binding.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		binding.binding = bindings.size()
		binding.add_id(buffer)
		bindings.append(binding)
	group = rd.uniform_set_create(bindings,shader,0)
	return group.is_valid() and pipeline.is_valid()


func release() -> void:
	if not rd: return
	for rid: RID in [group,tile,faces,pipeline,shader]:
		if rid.is_valid(): rd.free_rid(rid)
	rd.free()


func gather() -> PackedByteArray:
	var data := PackedByteArray()
	for v in views:
		var photo := v.get_texture().get_image()
		if photo.get_format()!=Image.FORMAT_RGBAH: photo.convert(Image.FORMAT_RGBAH)
		data.append_array(photo.get_data())
	assert(data.size()==6*FACE_BYTES)
	rd.buffer_update(faces,0,data.size(),data)
	var draw := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(draw,pipeline)
	rd.compute_list_bind_uniform_set(draw,group,0)
	var offset := 0
	for mip in 8:
		var width := Field.SIZE>>mip
		var params := PackedInt32Array([width,RES,mip,offset])
		rd.compute_list_set_push_constant(draw,params.to_byte_array(),16)
		rd.compute_list_dispatch(draw,(width+7)>>3,(width+7)>>3,1)
		offset+=width*width
	rd.compute_list_end()
	rd.submit()
	rd.sync()
	var rgba := rd.buffer_get_data(tile)
	# Drop the unused alpha without asking Image.convert to regenerate
	# the hand-filtered mip chain in logarithmic colour space.
	var rgb := PackedByteArray()
	rgb.resize(Field.BYTES+1)
	for i in PIXELS:
		rgb.encode_u32(i*3,rgba.decode_u32(i*4))
	rgb.resize(Field.BYTES)
	return rgb


func run() -> void:
	var ids := []
	for arg in OS.get_cmdline_user_args():
		if arg.is_valid_int(): ids.append(arg.to_int())
	if ids.is_empty(): ids=range(Course.NAMES.size())
	# Keep the preview window clear. The subviewports share just one world.
	root.disable_3d = true
	for axis: Vector3 in SAMPLE: view(root.world_3d if root.world_3d else root.find_world_3d(),axis)
	if not prepare():
		push_error("A local rendering device and Art/Environment/prefilter.glsl are required")
		release()
		await Profile.close_game(self,1)
		return
	var total := 0
	for id in ids:
		var before := Time.get_ticks_msec()
		var course := Course.new(id)
		var stage := Stage.new()
		root.add_child(stage)
		stage.build(course,2)
		stage.env.ssao_enabled=false
		stage.env.glow_enabled=false
		stage.env.adjustment_enabled=false
		stage.env.volumetric_fog_enabled=false
		stage.env.ssr_enabled=false
		stage.env.ssil_enabled=false
		# Measure scene light in linear HDR, before the screen transform.
		# Tonemapping and exposure belong to the player's viewport.
		stage.env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		stage.env.tonemap_exposure=1.
		stage.sun.directional_shadow_max_distance=312.
		stage.sun.shadow_enabled=true
		var field := Field.new()
		field.locate(course)
		for cam in eyes:
			cam.position = field.points[0]
			stage.observe(cam)
		var bytes := PackedByteArray()
		for q in range(-18,field.points.size()):
			for i in 6:
				eyes[i].position = field.points[maxi(0,q)]
				views[i].render_target_update_mode = SubViewport.UPDATE_ONCE
			stage.advance(0.)
			await process_frame
			await RenderingServer.frame_post_draw
			if q>=0: bytes.append_array(gather())
			if (q+1)%100==0 and q>=0:
				print(Course.ALL_KEYS[id]," ",q+1,"/",field.points.size()," in ",Time.get_ticks_msec()-before," ms")
		if bytes.size()!=Field.BYTES*field.points.size() or bytes[-3]+bytes[-2]+bytes[-1]==0:
			push_error("Empty radiance for "+Course.ALL_KEYS[id])
			release()
			await Profile.close_game(self,1)
			return
		var payload := bytes.compress(FileAccess.COMPRESSION_ZSTD) if id>=Course.Tour.FIRST else bytes
		if id>=Course.Tour.FIRST and payload.decompress(bytes.size(),FileAccess.COMPRESSION_ZSTD)!=bytes:
			push_error("Radiance compression failed on "+Course.ALL_KEYS[id])
			release()
			await Profile.close_game(self,1)
			return
		var file := FileAccess.open(Field.PATH%Course.ALL_KEYS[id],FileAccess.WRITE)
		if not file:
			push_error("Cannot store radiance")
			release()
			await Profile.close_game(self,1)
			return
		file.store_buffer((Field.COMPRESSED if id>=Course.Tour.FIRST else Field.SIGNATURE).to_ascii_buffer())
		file.store_32(Field.SIZE)
		file.store_32(field.points.size())
		file.store_32(field.stamp())
		file.store_buffer(payload)
		file.close()
		total+=field.points.size()
		print(Course.ALL_KEYS[id]," ",field.points.size()," positions, ",payload.size(),"/",bytes.size()," bytes, ",Time.get_ticks_msec()-before," ms")
		# Let the final asynchronous pipeline writes finish before removing
		# the six views. Only the offline tool waits here.
		if id==ids.back():
			Engine.max_fps=60
			for i in 180: await process_frame
		stage.queue_free()
		await process_frame
		await process_frame
	release()
	for v in views: v.queue_free()
	for i in 8: await process_frame
	print("Baked ",total," positions")
	await Profile.close_game(self)
