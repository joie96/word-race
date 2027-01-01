extends SceneTree
## Build two sprigs from each CC0 chart. The importer runs outside the game.
## Each family occupies one column, with a transparent guard band between
## its two variations. Blender bends the same cutout around the leaflet
## midribs. Lower mesh levels use exactly the same UVs.
const ART := "res://../Art/Environment/"
const SOURCES := ["tree_small_02_leaves_", "island_tree_02_leaves_", "shrub_01_", "jacaranda_tree_leaves_"]
const SIZE := 4096
const W := 1024
const STRIP := W*SIZE*4
var needles := false


func _initialize() -> void:
	run.call_deferred()


func pack(rd: RenderingDevice, pipeline: RID, shader: RID, i: int, output: Array[Image]) -> bool:
	var w := 4096
	var family: String = SOURCES[i]
	if needles: family="pine_tree_01_twig_" if i<2 else "fir_tree_01_twig_"
	var root := ART+"Leaves/"
	var channels := PackedByteArray()
	for kind: String in ["diff","alpha","nor_gl","arm"]:
		var path: String = root+family+kind+"_4k"+(".png" if kind=="alpha" else ".jpg")
		var scan := Image.load_from_file(ProjectSettings.globalize_path(path))
		if not scan or scan.get_size()!=Vector2i(w,w):
			push_error("Missing or invalid CC0 chart "+path)
			return false
		scan.convert(Image.FORMAT_RGBA8)
		channels.append_array(scan.get_data())
	var uniforms: Array[RDUniform] = []
	var buffers: Array[RID] = []
	for n in 2:
		var b:=rd.storage_buffer_create(2*STRIP if n==0 else channels.size(),PackedByteArray() if n==0 else channels)
		var u:=RDUniform.new()
		u.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		u.binding=n
		u.add_id(b)
		buffers.append(b)
		uniforms.append(u)
	var bound:=rd.uniform_set_create(uniforms,shader,0)
	var cmd:=rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cmd,pipeline)
	rd.compute_list_bind_uniform_set(cmd,bound,0)
	var params:=PackedInt32Array([i,w,W,SIZE])
	rd.compute_list_set_push_constant(cmd,params.to_byte_array(),16)
	rd.compute_list_dispatch(cmd,W>>3,SIZE>>3,1)
	rd.compute_list_end()
	rd.submit()
	rd.sync()
	var data:=rd.buffer_get_data(buffers[0])
	rd.free_rid(bound)
	for b in buffers: rd.free_rid(b)
	for j in 2:
		var strip:=Image.create_from_data(W,SIZE,false,Image.FORMAT_RGBA8,data.slice(j*STRIP,(j+1)*STRIP))
		output[j].blit_rect(strip,Rect2i(0,0,W,SIZE),Vector2i(i*W,0))
	print("Leaflets ",family," ",Time.get_ticks_msec()," ms")
	return true


func run() -> void:
	needles=OS.get_cmdline_user_args().has("--needles")
	var output:="res://assets/Specimens/" if needles else "res://assets/Scenery/Detail/"
	if OS.get_cmdline_user_args().has("--preview"): output="res://../Build/Work26/Commons/TreeSources/"
	var rd:=RenderingServer.create_local_rendering_device()
	if not rd:
		push_error("Rendering device unavailable")
		quit(1)
		return
	var code:=RDShaderSource.new()
	code.source_compute=FileAccess.get_file_as_string(ProjectSettings.globalize_path(ART+("needles.glsl" if needles else "sprays.glsl")))
	var bin:=rd.shader_compile_spirv_from_source(code)
	if bin.compile_error_compute!="":
		push_error(bin.compile_error_compute)
		rd.free()
		quit(1)
		return
	var shader:=rd.shader_create_from_spirv(bin)
	var pipeline:=rd.compute_pipeline_create(shader)
	var surfaces:Array[Image]=[]
	for i in 2: surfaces.append(Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8))
	var ok:=true
	for i in SOURCES.size():
		if not pack(rd,pipeline,shader,i,surfaces):
			ok=false
			break
	rd.free_rid(pipeline)
	rd.free_rid(shader)
	rd.free()
	if not ok:
		quit(1)
		return
	for i in 2:
		var name:="Needles" if needles else "Crown"
		var file:=ProjectSettings.globalize_path(output+name+(".png" if i==0 else "Light.png"))
		if not surfaces[i].get_used_rect().has_area() or surfaces[i].save_png(file)!=OK:
			push_error("Cannot write "+file)
			ok=false
	print("Baked four columns of sprigs, ",Time.get_ticks_msec()," ms")
	quit(0 if ok else 1)
