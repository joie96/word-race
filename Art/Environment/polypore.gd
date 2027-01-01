extends SceneTree
## Offline relief and pigmentation. The runtime samples one 4K material,
## regardless of the number of folds and pores on a fruiting body.
const WIDTH:=4096
const HEIGHT:=2048
const ART:="res://../Art/Environment/"
const DEST:="res://assets/Scenery/Detail/Polypore.png"


func _initialize()->void:
	run.call_deferred()


func run()->void:
	var rd:=RenderingServer.create_local_rendering_device()
	if not rd:
		push_error("No rendering device")
		quit(1)
		return
	var source:=RDShaderSource.new()
	source.source_compute=FileAccess.get_file_as_string(ProjectSettings.globalize_path(ART+"polypore.glsl"))
	var code:=rd.shader_compile_spirv_from_source(source)
	if not code.compile_error_compute.is_empty():
		push_error(code.compile_error_compute)
		rd.free()
		quit(1)
		return
	var shader:=rd.shader_create_from_spirv(code)
	var pipeline:=rd.compute_pipeline_create(shader)
	var uniforms:Array[RDUniform]=[]
	var storage:Array[RID]=[]
	for i in 2:
		var b:=rd.storage_buffer_create(WIDTH*HEIGHT*(16 if i==0 else 4))
		var u:=RDUniform.new()
		u.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		u.binding=i
		u.add_id(b)
		uniforms.append(u)
		storage.append(b)
	var bound:=rd.uniform_set_create(uniforms,shader,0)
	var cmd:=rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cmd,pipeline)
	rd.compute_list_bind_uniform_set(cmd,bound,0)
	for stage in 2:
		if stage:rd.compute_list_add_barrier(cmd)
		var params:=PackedInt32Array([stage,WIDTH,HEIGHT,0])
		rd.compute_list_set_push_constant(cmd,params.to_byte_array(),16)
		rd.compute_list_dispatch(cmd,WIDTH>>3,HEIGHT>>3,1)
	rd.compute_list_end()
	rd.submit()
	rd.sync()
	var bytes:=rd.buffer_get_data(storage[1])
	rd.free_rid(bound)
	for b in storage:rd.free_rid(b)
	rd.free_rid(pipeline)
	rd.free_rid(shader)
	rd.free()
	var img:=Image.create_from_data(WIDTH,HEIGHT,false,Image.FORMAT_RGBA8,bytes)
	if img==null or not img.get_used_rect().has_area() or img.save_png(ProjectSettings.globalize_path(DEST))!=OK:
		push_error("Cannot bake porous surface")
		quit(1)
		return
	print("Polypore ",img.get_size()," two sides at ",Time.get_ticks_msec()," ms")
	quit()
