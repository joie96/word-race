extends SceneTree
## Offline moulding dies in track metres. Each finish ships two packed
## BC7 maps. Pass --sheet=sawmill for the interlocking jungle plates.
const ROWS := 256
const PATTERNS := {
	"port":["panels",4096,2560,"Scenery/Detail","PortSkin","PortProfile"],
	"sawmill":["sawmill",4096,4096,"Scenery/Detail","MillEnamel","MillStamp"],
	"dock":["dock",4096,4096,"Scenery/Detail","QuayEnamel","QuayStamp"],
	"finish":["enamels",2048,2048,"data/paint","pearl","weave"],
	"sprays":["sylvan",2048,2048,"Scenery/Detail","PineTips","MapleTips"]
}


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var key := "port"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sheet="): key=arg.trim_prefix("--sheet=")
	if key not in PATTERNS:
		push_error("Unknown material "+key)
		quit(1)
		return
	var pattern: Array=PATTERNS[key]
	var width: int=pattern[1]
	var height: int=pattern[2]
	var bytes:=width*ROWS*4
	var files:=pattern.slice(4)
	var rd := RenderingServer.create_local_rendering_device()
	if not rd:
		push_error("A local rendering device is required")
		quit(1)
		return
	var code:=RDShaderSource.new()
	var folder := ProjectSettings.globalize_path("res://../Art/Environment/")
	var material := FileAccess.get_file_as_string(folder+"%s.glsl"%pattern[0])
	if key in ["sawmill","dock"]:
		material=FileAccess.get_file_as_string(folder+"press.glsl").replace('#include "die.glsl"',material)
	code.source_compute=material
	var bin:=rd.shader_compile_spirv_from_source(code)
	if bin.compile_error_compute!="":
		push_error(bin.compile_error_compute)
		rd.free()
		quit(1)
		return
	var shader:=rd.shader_create_from_spirv(bin)
	var pipeline:=rd.compute_pipeline_create(shader)
	var binding:=RDUniform.new()
	binding.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	binding.binding=0
	var buffer:=rd.storage_buffer_create(bytes*2)
	binding.add_id(buffer)
	var uniforms:=rd.uniform_set_create([binding],shader,0)
	var surfaces:Array[Image]=[]
	for name in files:
		surfaces.append(Image.create_empty(width,height,false,Image.FORMAT_RGBA8))
	for y in range(0,height,ROWS):
		var params:=PackedInt32Array([width,height,y,ROWS])
		var draw:=rd.compute_list_begin()
		rd.compute_list_bind_compute_pipeline(draw,pipeline)
		rd.compute_list_bind_uniform_set(draw,uniforms,0)
		rd.compute_list_set_push_constant(draw,params.to_byte_array(),16)
		rd.compute_list_dispatch(draw,width>>3,ROWS>>3,1)
		rd.compute_list_end()
		rd.submit()
		rd.sync()
		var data:=rd.buffer_get_data(buffer)
		for index in surfaces.size():
			var strip:=Image.create_from_data(width,ROWS,false,Image.FORMAT_RGBA8,data.slice(index*bytes,(index+1)*bytes))
			surfaces[index].blit_rect(strip,Rect2i(0,0,width,ROWS),Vector2i(0,y))
	for rid in [uniforms,buffer,pipeline,shader]:rd.free_rid(rid)
	rd.free()
	var status:=0
	for i in surfaces.size():
		var file: String=ProjectSettings.globalize_path("res://assets/"+pattern[3]+"/"+files[i]+".png")
		if not surfaces[i].get_used_rect().has_area() or surfaces[i].get_pixel(10,10).r==0. or surfaces[i].save_png(file)!=OK:
			push_error("Cannot bake "+file)
			status=1
		else:
			print(files[i]," ",surfaces[i].get_size()," ",Time.get_ticks_msec(),"ms")
	quit(status)
