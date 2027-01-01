extends SceneTree
## Offline spherical cloud volumes, one set of light channels per sky.
## godot --path Game --script ../Art/Environment/billows.gd -- vc2 om1
## Godot 4.8, local compute device. No external tools, image sources or plug-ins.
const Course = preload("res://race/course.gd")
const Stage = preload("res://race/stage.gd")
const ROWS := 16
# Seed, density threshold, vertical extent, edge erosion, base, scale, drift.
const BANK := {
	"clng":[2.4,.51,2.1,1.3,1.46,.92,.72],
	"vc2":[4.6,.37,4.41,1.11,1.13,.77,.32],
	"vc1":[6.3,.571,5.2,.89,1.26,.62,.48],
	"om1":[9.7,.458,4.16,1.23,1.82,.81,-.65],
	"vj2":[11.1,.577,3.8,1.04,1.27,.91,.21],
	"sc2":[13.7,.491,4.72,.92,1.01,.71,.46],
	"ed1":[14.4,.55,2.22,1.07,1.21,.69,.76],
	"ic2":[16.5,.643,3.83,.81,1.21,.64,.31],
	"om2":[18.3,.456,4.83,1.24,1.27,.76,-.38],
	"ed2":[21.1,.471,3.27,.73,1.32,.82,.39],
	"sc1":[24.7,.429,2.28,1.09,1.61,.62,1.32],
	"ic1":[28.7,.496,2.5,1.1,1.3,.86,1.2],
	"vj1":[31.2,.553,4.22,1.13,1.13,.75,.35]
}
var rd: RenderingDevice
var shader: RID
var storage: RID
var pipeline: RID
var uniforms: RID
var width := 8192
var ss := 4


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var draft := args.has("--draft")
	if draft:
		width = 4096
		ss = 1
	var target := ProjectSettings.globalize_path("res://assets/Skies")
	if draft: target=ProjectSettings.globalize_path("res://../Build/Work26/Skies")
	DirAccess.make_dir_recursive_absolute(target)
	rd=RenderingServer.create_local_rendering_device()
	if not rd:
		push_error("A local compute device is required")
		quit(1)
		return
	var code:=RDShaderSource.new()
	code.source_compute=FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://../Art/Environment/billows.glsl"))
	var bin:=rd.shader_compile_spirv_from_source(code)
	if bin.compile_error_compute!="":
		push_error(bin.compile_error_compute)
		rd.free()
		quit(1)
		return
	shader=rd.shader_create_from_spirv(bin)
	pipeline=rd.compute_pipeline_create(shader)
	var binding:=RDUniform.new()
	binding.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	binding.binding=0
	storage=rd.storage_buffer_create(width*ROWS*4)
	binding.add_id(storage)
	uniforms=rd.uniform_set_create([binding],shader,0)
	var status:=0
	var count:=0
	for key: String in BANK:
		if not args.has(key) and not args.has("--all"):continue
		var path:=target.path_join(key+".png")
		var t:=Time.get_ticks_msec()
		var result:=render(key)
		var bounds:=result.get_used_rect()
		if result.save_png(path)!=OK or bounds.size.x<1:
			push_error("Cloud bank failed for "+key)
			status=1
			break
		count+=1
		print("Clouds ",key," ",bounds," ",Time.get_ticks_msec()-t,"ms ",path)
		for j in 2: await process_frame
	for rid in [uniforms,storage,pipeline,shader]:rd.free_rid(rid)
	rd.free()
	if count==0: status=1
	quit(status)


func render(key: String) -> Image:
	var sun: Vector3 = Stage.SUN[Course.KEYS.find(key)].normalized()
	var p: Array = BANK[key]
	var height:=width>>2
	var canvas:=Image.create_empty(width,height,false,Image.FORMAT_RGBA8)
	var params:=PackedFloat32Array([width,height,0,ss,p[0],sun.y,p[1],p[2],p[3],p[4],p[5],p[6]])
	for row in range(0,height,ROWS):
		params[2]=row
		var draw:=rd.compute_list_begin()
		rd.compute_list_bind_compute_pipeline(draw,pipeline)
		rd.compute_list_bind_uniform_set(draw,uniforms,0)
		rd.compute_list_set_push_constant(draw,params.to_byte_array(),48)
		rd.compute_list_dispatch(draw,width>>3,ROWS>>3,1)
		rd.compute_list_end()
		rd.submit()
		rd.sync()
		var pixels:=rd.buffer_get_data(storage)
		var strip:=Image.create_from_data(width,ROWS,false,Image.FORMAT_RGBA8,pixels)
		canvas.blit_rect(strip,Rect2i(0,0,width,ROWS),Vector2i(0,row))
	canvas.convert(Image.FORMAT_RGB8)
	return canvas
