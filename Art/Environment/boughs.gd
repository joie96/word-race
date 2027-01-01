extends SceneTree
## Build the fern fans and palm fronds from the scanned Poly Haven maps.
## Broadleaf crowns and acacia are packed separately by sprays.gd.
const SIZE := 4096
const TILES := 32
const ROWS := 256
const STRIP := SIZE*ROWS*4
const ART := "res://../Art/Environment/"
const OUTPUT := "res://assets/Scenery/Detail/"
# Left, top, width, height and point of attachment in the source chart.
var scans: Array = []
var fern:=false
var palm:=false
var pieces := PackedFloat32Array()
var bins: Array[PackedInt32Array] = []
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	run.call_deferred()


func place(p: Vector2, axis: Vector2, width: float, scan: int, depth: float, tone: float) -> void:
	var r := Vector2(width,width)
	var lo := Vector2i((p.min(p+axis)-r)*TILES).clampi(0,TILES-1)
	var hi := Vector2i((p.max(p+axis)+r)*TILES).clampi(0,TILES-1)
	var layer := pieces.size()/12
	var pivot := .5
	var rect := Rect2()
	if scan>=0:
		var b: Array = scans[scan]
		pivot=(b[4]-b[0])/float(b[2])
		var scale:=1 if fern else 2
		rect=Rect2(b[0]*scale,b[1]*scale,b[2]*scale,b[3]*scale)
	pieces.append_array(PackedFloat32Array([p.x,p.y,axis.x,axis.y,
		width,pivot,depth,tone,rect.position.x,rect.position.y,rect.size.x,rect.size.y]))
	for j in range(lo.y,hi.y+1):
		for i in range(lo.x,hi.x+1):bins[j*TILES+i].append(layer)


func stem(p: Vector2, end: Vector2, thickness: float, depth: float) -> void:
	place(p,end-p,thickness,-1,depth,.46)


func fern_fan() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path(ART+"rosette.json")))
	scans=layout.scans
	bins.resize(TILES*TILES)
	for k in bins.size():bins[k]=PackedInt32Array()
	for i in scans.size():
		var a: Array = scans[i]
		var pivot:float=(a[4]-a[0])/float(a[2])
		var width:=float(layout.width)
		var start:=Vector2((i+.5)/scans.size()+(pivot-.5)*width,float(layout.base))
		var limb:=Vector2(0.,-float(layout.length))
		stem(start+Vector2(0.,.008),start+limb*.078,width*.086,.094)
		place(start,limb,width,i,.51,[.783,.429,.293,.386,.557][i])


func isolated_ferns(raw: PackedByteArray) -> PackedByteArray:
	# Several detached slivers cross the five bounding rectangles in
	# the source scan. Keep the eight-connected pixels belonging to each
	# individual stalk, even if a neighbouring tip falls inside its box.
	var clean:=PackedByteArray()
	clean.resize(raw.size())
	var todo:=PackedInt32Array()
	todo.resize(800000)
	var steps:=[-SIZE-1,-SIZE,-SIZE+1,-1,1,SIZE-1,SIZE,SIZE+1]
	for rect: Array in scans:
		var seed:=int(rect[4])+int(rect[5])*SIZE
		if seed<0 or seed>=SIZE*SIZE or raw[seed*4]<=47 or clean[seed*4]>0:
			push_error("Missing or repeated fern stem "+str(rect))
			return PackedByteArray()
		var n:=1
		var head:=0
		todo[0]=seed
		clean[seed*4]=raw[seed*4]
		while head<n:
			var idx:=todo[head]
			head+=1
			if idx<SIZE or idx>=SIZE*(SIZE-1) or idx%SIZE==0 or idx%SIZE==SIZE-1:
				push_error("Unexpected cut on the border of the fern scan")
				return PackedByteArray()
			for offset:int in steps:
				var p:=idx+offset
				if clean[4*p]>0 or raw[4*p]<=47:continue
				if n>=todo.size():
					push_error("Fern component is too large")
					return PackedByteArray()
				clean[4*p]=raw[4*p]
				todo[n]=p
				n+=1
		if n<300000 or n>800000:
			push_error("Fern component lost "+str(rect)+" "+str(n))
			return PackedByteArray()
		print("Attached fern tissue ",rect," ",n)
	return clean


# Paired narrow leaflets with a clear midrib and irregular tips. Sample
# the same physical Island Tree surfaces as the rest of the tropical kit.
func palm_fan() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path(ART+"pinnae.json")))
	scans=layout.charts
	bins.resize(TILES*TILES)
	for k in bins.size():bins[k]=PackedInt32Array()
	var margin:=float(layout.margin)
	var span:=.5-margin
	for k in 3:
		var offset:=Vector2(k%2,k/2)*.5+Vector2.ONE*(margin*.5)
		var prev:=offset+Vector2(.5,1.003)*span
		for j in 17:
			var t:=float(j)/16.
			var socket:=offset+Vector2(.5,.996-.888*t)*span
			stem(prev,socket,(.029-.015*t)*span,.837)
			prev=socket
		for row: Array in layout.fronds[k]:
			var node:=offset+Vector2(row[0],row[1])*span
			var limb:=Vector2(row[2],row[3])*span
			stem(node,node+limb*.193,.0071*span,.118)
			place(node,limb,float(row[4])*span,int(row[5]),.247+.264*float(row[6]),row[7])
	# In the fourth chart, every scan has its own strip. Extend a short
	# stalk across the cut petiole so no transparent gap can open at its base.
	for i in scans.size():
		var a: Array = scans[i]
		var pivot:float=(a[4]-a[0])/float(a[2])
		var width:=.5*float(layout.width)
		var start:=Vector2(.5+.5*(i+.5)/8.+(pivot-.5)*width,.5+.5*float(layout.end))
		var limb:=Vector2(.0,-.5*float(layout.length))
		stem(start+Vector2(.0,.007),start+limb*.231,width*.223,.174)
		place(start,limb,width,i,.437,.513)
	print("Palm chart elements ",pieces.size()/12)


func get_texture(file: String) -> PackedByteArray:
	var picture:=Image.load_from_file(ProjectSettings.globalize_path(ART+"Leaves/"+file))
	if not picture or picture.get_size()!=Vector2i.ONE*4096:
		push_error("Missing or invalid CC0 leaf atlas "+file)
		return PackedByteArray()
	picture.convert(Image.FORMAT_RGBA8)
	if fern and "alpha" in file:return isolated_ferns(picture.get_data())
	return picture.get_data()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	fern="--fern" in args
	palm="--palm" in args
	if fern==palm:
		push_error("Choose --fern or --palm. For broadleaf crowns use sprays.gd.")
		quit(1)
		return
	if palm: palm_fan()
	else: fern_fan()
	var refs := PackedInt32Array()
	var indices := PackedInt32Array()
	for group in bins:
		refs.append(indices.size())
		refs.append(group.size())
		indices.append_array(group)
	var sources_rgba:=PackedByteArray()
	var atlas:="fern_02_" if fern else "island_tree_02_leaves_"
	var resolution:="4k"
	for layer: String in ["diff","alpha","nor_gl","arm"]:
		var pixels:=get_texture(atlas+layer+"_"+resolution+(".png" if layer=="alpha" else ".jpg"))
		if pixels.is_empty():
			quit(1)
			return
		sources_rgba.append_array(pixels)
	var rd:=RenderingServer.create_local_rendering_device()
	if not rd:
		push_error("A rendering device is required to prepare the CC0 leaves")
		quit(1)
		return
	var code:=RDShaderSource.new()
	code.source_compute=FileAccess.get_file_as_string(ProjectSettings.globalize_path(ART+"boughs.glsl"))
	if palm: code.source_compute=code.source_compute.replace("#define SCAN_SIZE 4096","#define SCAN_SIZE 4096\n#define PALM")
	var bin:=rd.shader_compile_spirv_from_source(code)
	if bin.compile_error_compute!="":
		push_error(bin.compile_error_compute)
		rd.free()
		quit(1)
		return
	var shader:=rd.shader_create_from_spirv(bin)
	var pipeline:=rd.compute_pipeline_create(shader)
	var sets: Array[RDUniform]=[]
	var buffers: Array[RID]=[]
	for payload:PackedByteArray in [PackedByteArray(),pieces.to_byte_array(),refs.to_byte_array(),
			indices.to_byte_array(),sources_rgba]:
		var binding:=RDUniform.new()
		binding.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		binding.binding=sets.size()
		var size:=2*STRIP if sets.is_empty() else payload.size()
		var buffer:=rd.storage_buffer_create(size,payload)
		binding.add_id(buffer)
		sets.append(binding)
		buffers.append(buffer)
	var bound:=rd.uniform_set_create(sets,shader,0)
	var surfaces:Array[Image]=[]
	for i in 2:surfaces.append(Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8))
	for y in range(0,SIZE,ROWS):
		var params:=PackedInt32Array([SIZE,TILES,y,ROWS])
		var draw:=rd.compute_list_begin()
		rd.compute_list_bind_compute_pipeline(draw,pipeline)
		rd.compute_list_bind_uniform_set(draw,bound,0)
		rd.compute_list_set_push_constant(draw,params.to_byte_array(),16)
		rd.compute_list_dispatch(draw,SIZE>>3,ROWS>>3,1)
		rd.compute_list_end()
		rd.submit()
		rd.sync()
		var data:=rd.buffer_get_data(buffers[0])
		for index in 2:
			var strip:=Image.create_from_data(SIZE,ROWS,false,Image.FORMAT_RGBA8,data.slice(index*STRIP,(index+1)*STRIP))
			surfaces[index].blit_rect(strip,Rect2i(0,0,SIZE,ROWS),Vector2i(0,y))
	rd.free_rid(bound)
	for buffer in buffers:rd.free_rid(buffer)
	rd.free_rid(pipeline)
	rd.free_rid(shader)
	rd.free()
	var status:=0
	for i in 2:
		var label:="PalmLeaf" if palm else "Frond"
		var file:=ProjectSettings.globalize_path(OUTPUT+label+("Light.png" if i else ".png"))
		if not surfaces[i].get_used_rect().has_area() or surfaces[i].save_png(file)!=OK:
			push_error("Cannot write "+file)
			status=1
		else:print(file," ",surfaces[i].get_size()," ",Time.get_ticks_msec()," ms")
	quit(status)
