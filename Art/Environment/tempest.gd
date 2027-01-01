extends SceneTree
## Build from the same world-space end points and sun as the race.
## Two storage buffers ping-pong through density, lighting and filtered mips.
const Storm = preload("res://world/storm_field.gd")
const Roads = preload("res://world/road_mesh.gd")
const Stage = preload("res://race/stage.gd")
var rd: RenderingDevice
var shader: RID
var pipeline: RID


func _initialize() -> void:
	run.call_deferred()


func process_volume(sector: int, n: int, aperture: Array) -> bool:
	var a: Vector3=aperture[0]
	var axis := a.direction_to(aperture[1])
	var right := Vector3.UP.cross(axis).normalized()
	var normal := Basis(right,axis.cross(right),axis)
	var sun: Vector3 = (normal.inverse()*Stage.SUN[sector]).normalized()
	var extent := Storm.box(aperture)
	var sz := Storm.dimensions(extent)
	var size := sz.x*sz.y*sz.z*4
	var buffers: Array[RID]=[rd.storage_buffer_create(size),rd.storage_buffer_create(size)]
	var bindings: Array[RID]=[]
	for i in 2:
		var uniforms: Array[RDUniform]=[]
		for j in 2:
			var u:=RDUniform.new()
			u.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
			u.binding=j
			u.add_id(buffers[i^j])
			uniforms.append(u)
		bindings.append(rd.uniform_set_create(uniforms,shader,0))
	var path:=Storm.path(sector,n)
	var bytes:=PackedByteArray()
	bytes.append_array(Storm.MAGIC.to_ascii_buffer())
	bytes.append_array(PackedInt32Array([sz.x,sz.y,sz.z]).to_byte_array())
	for step in Storm.LEVELS+1:
		var input := maxi(0,step-1)%2
		var params:=PackedFloat32Array([float(sz.x),float(sz.y),float(sz.z),0.,
			extent.x,extent.y,extent.z,sector*4.137+n*47.16,
			aperture[2].x,aperture[2].y,extent.z-19.,float(step),sun.x,sun.y,sun.z,0.])
		var draw:=rd.compute_list_begin()
		rd.compute_list_bind_compute_pipeline(draw,pipeline)
		rd.compute_list_bind_uniform_set(draw,bindings[input],0)
		rd.compute_list_set_push_constant(draw,params.to_byte_array(),64)
		rd.compute_list_dispatch(draw,ceili(sz.x/8.),ceili(sz.y/8.),ceili(sz.z/4.))
		rd.compute_list_end()
		rd.submit()
		rd.sync()
		if step==0: continue
		var raw:=rd.buffer_get_data(buffers[1-input],0,sz.x*sz.y*sz.z*4)
		var packed:=raw.compress(FileAccess.COMPRESSION_ZSTD)
		bytes.append_array(PackedInt32Array([packed.size()]).to_byte_array())
		bytes.append_array(packed)
		print(path," ",sz," -> ",packed.size()," bytes at ",Time.get_ticks_msec()," ms")
		sz/=2
	for group in bindings: rd.free_rid(group)
	for buffer in buffers: rd.free_rid(buffer)
	var out:=FileAccess.open(path,FileAccess.WRITE)
	if not out: return false
	var valid:=out.store_buffer(bytes)
	out.close()
	return valid


func run() -> void:
	rd=RenderingServer.create_local_rendering_device()
	if not rd:
		push_error("A compute device is required")
		quit(1)
		return
	var code:=RDShaderSource.new()
	code.source_compute=FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://../Art/Environment/tempest.glsl"))
	var bin:=rd.shader_compile_spirv_from_source(code)
	if bin.compile_error_compute!="":
		push_error(bin.compile_error_compute)
		rd.free()
		quit(1)
		return
	shader=rd.shader_create_from_spirv(bin)
	pipeline=rd.compute_pipeline_create(shader)
	var valid:=true
	for sector: int in Roads.STORMS:
		for n in Roads.STORMS[sector].size():
			valid=process_volume(sector,n,Roads.STORMS[sector][n]) and valid
	rd.free_rid(pipeline)
	rd.free_rid(shader)
	rd.free()
	print("Storm volumes ready ",valid)
	quit(0 if valid else 1)
