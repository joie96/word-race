extends SceneTree
## The 4K fir masks from sprays.gd --needles carry the snow. Bake local
## accumulation, a powder surface and its gradients in the art pass so the
## game only needs two texture samples per branch.
const SIDE:=1024
const SIZE:=4*SIDE
const GRID:=SIDE/4
const ART:="res://../Art/Environment/"
const DEST:="res://assets/Specimens/"
const SNOW:="res://assets/surfaces/snow_02/"


func _initialize() -> void:
	run.call_deferred()


func raw(file: String,side: int) -> PackedByteArray:
	var scan:=Image.load_from_file(ProjectSettings.globalize_path(file))
	if not scan or scan.get_size()!=Vector2i(side,side):
		push_error("Missing or invalid chart "+file)
		return PackedByteArray()
	scan.convert(Image.FORMAT_RGBA8)
	return scan.get_data()


func run() -> void:
	var fir:=raw(DEST+"Needles.png",SIZE)
	var powder:=raw(SNOW+"albedo.jpg",SIZE)
	powder.append_array(raw(SNOW+"normal.jpg",SIZE))
	powder.append_array(raw(SNOW+"arm.jpg",SIZE/2))
	if fir.size()!=SIZE*SIZE*4 or powder.size()!=SIZE*SIZE*9:
		quit(1)
		return
	var rd:=RenderingServer.create_local_rendering_device()
	if not rd:
		push_error("No rendering device")
		quit(1)
		return
	var source:=RDShaderSource.new()
	source.source_compute=FileAccess.get_file_as_string(ProjectSettings.globalize_path(ART+"rime.glsl"))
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
	for i in 6:
		var b:RID
		if i<2:b=rd.storage_buffer_create(fir.size(),fir) if i==0 else rd.storage_buffer_create(powder.size(),powder)
		else:b=rd.storage_buffer_create(GRID*GRID*16 if i<4 else SIDE*SIDE*8)
		var u:=RDUniform.new()
		u.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		u.binding=i
		u.add_id(b)
		uniforms.append(u)
		storage.append(b)
	var bound:=rd.uniform_set_create(uniforms,shader,0)
	var surfaces:Array[Image]=[]
	for i in 2:surfaces.append(Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8))
	for col in 4:
		for row in 4:
			var cmd:=rd.compute_list_begin()
			rd.compute_list_bind_compute_pipeline(cmd,pipeline)
			rd.compute_list_bind_uniform_set(cmd,bound,0)
			for stage in 5:
				if stage:rd.compute_list_add_barrier(cmd)
				var params:=PackedInt32Array([col,row,stage,SIZE])
				var groups:=GRID>>3 if stage<3 else SIDE>>3
				rd.compute_list_set_push_constant(cmd,params.to_byte_array(),16)
				rd.compute_list_dispatch(cmd,groups,groups,1)
			rd.compute_list_end()
			rd.submit()
			rd.sync()
			var bytes:=rd.buffer_get_data(storage[5])
			for j in 2:
				var count:=SIDE*SIDE*4
				var img:=Image.create_from_data(SIDE,SIDE,false,Image.FORMAT_RGBA8,bytes.slice(j*count,(j+1)*count))
				surfaces[j].blit_rect(img,Rect2i(0,0,SIDE,SIDE),Vector2i(col*SIDE,row*SIDE))
	rd.free_rid(bound)
	for b in storage:rd.free_rid(b)
	rd.free_rid(pipeline)
	rd.free_rid(shader)
	rd.free()
	var ok:=true
	for i in 2:
		var name:="Frost.png" if i==0 else "FrostLight.png"
		var file:=ProjectSettings.globalize_path(DEST+name)
		if not surfaces[i].get_used_rect().has_area() or surfaces[i].save_png(file)!=OK:
			push_error("Cannot write "+file)
			ok=false
	print("Frost 16 charts in two 4K surfaces at ",Time.get_ticks_msec()," ms")
	quit(0 if ok else 1)
