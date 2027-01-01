@tool
extends RefCounted
## Pixel error thresholds shared by model import, foliage and shadow shaders.
## The whole MultiMesh changes at once, including the largest stem in a cell.

const BROAD := [.012,.056,.182]
const POWDER := [.023,.093,0.]
const CUTS := {
	"IslandMaple":[.032,.094,0.],"IslandBorder":[.018,.047,0.],
	"Canopy":BROAD,"Kapok":BROAD,"RainTree":BROAD,"HighAlbizia":BROAD,"HighKapok":BROAD,
	"Raincrown":[.016,.071,.213],"Acacia":[.018,.052,.15],
	"Palm":[.0155,.052,.161],"Bush":[.011,.036,.105],"Ferns":[.011,.036,.105]
}


static func bind(batch: MultiMeshInstance3D, kind: String) -> void:
	var box:=batch.custom_aabb
	if not box.has_volume(): box=batch.multimesh.get_aabb()
	var steps:Array=POWDER if kind=="AlpineFir" else CUTS[kind]
	var edges:=Vector3(steps[0],steps[1],steps[2])*batch.lod_bias
	batch.set_instance_shader_parameter(&"leaf_center",box.get_center())
	batch.set_instance_shader_parameter(&"leaf_radius",box.size*.5)
	batch.set_instance_shader_parameter(&"leaf_edges",edges)


# Reuse the exact imported vertex streams (including masks and normals).
# Only the two short overlaps get an additional index buffer. On either
# side the renderer still draws just one of the original three levels.
static func overlap(form: ArrayMesh, winter := false) -> ArrayMesh:
	var surfaces: Array=form.get("_surfaces")
	var layer: Dictionary=surfaces[0]
	var levels: Array=layer.lods
	assert(levels.size()==4 and surfaces.size()==1)
	var next: Array=[]
	var previous: PackedByteArray=layer.index_data
	for i in [0,2]:
		var data: PackedByteArray=levels[i+1]
		var cut:float=POWDER[i/2] if winter else levels[i]
		# The original distant evergreen drops the entire upper tier of
		# branches. Keep the middle needle and bark index buffers. Only
		# the powder on those branches gets a cheaper tessellation.
		if winter and i==2 and form.get_meta("specimen").slot!="snow":break
		next.append_array([cut*.57,previous+data,cut,data])
		previous=data
	layer.lods=next
	var result:=ArrayMesh.new()
	result.set("_surfaces",surfaces)
	result.custom_aabb=form.custom_aabb
	result.set_meta("specimen",form.get_meta("specimen"))
	result.set_meta("overlap",true)
	return result


# At grazing light a change to the summit of a 500 m peak can shift its
# shadow by tens of metres across a road. Choose the ridge once, according
# to the user's LOD tier, for both the colour and the shadow passes.
const PEAKS := ["Massif","Saddle","Horn","Col"]
# A thin transparent glass shell shows twice the silhouette change
# (front and back) and has fewer than 1600 triangles at full quality.
const STABLE := PEAKS+["Biosphere"]


static func ridge(shape: Mesh,kind: String,tier: int) -> Mesh:
	if kind not in STABLE or not shape is ArrayMesh:return shape
	var surfaces:Array=shape.get("_surfaces")
	if surfaces.size()!=1 or not surfaces[0].has("lods"):return shape
	var layer:Dictionary=surfaces[0]
	var levels:Array=layer.lods
	var live:=mini(2-clampi(tier,0,2),levels.size()/2)
	if live>0:
		layer.index_data=levels[2*live-1]
		layer.index_count=layer.index_data.size()/(4 if layer.vertex_count>65536 else 2)
	layer.erase("lods")
	var result:=ArrayMesh.new()
	result.set("_surfaces",surfaces)
	result.resource_name=shape.resource_name
	result.custom_aabb=shape.custom_aabb
	result.set_meta("ridge_level",live)
	return result


# The stock simplifier shares the first vertices between many index sets.
# Keep the first three transitions independent for large foreground props.
# A packed prefix copy retains every UV/normal and never changes the
# full resolution surface. Tail LODs can reuse the last independent set.
const SHARED := [
	"Dynamo","Collector","Vent","Bathyscope","IrisPetals","GearJacket","LunarGlassA","CageLightA",
	"Meteor3","Meteor4","Meteor5","Schist","Cirque","FallenGate"
]


static func separate_forms(shape: ArrayMesh) -> ArrayMesh:
	if shape.get_surface_count()!=1:return shape
	var src:Dictionary=shape.get("_surfaces")[0]
	var levels:Array=src.get("lods",[])
	if levels.size()<4:return shape
	var streams:=shape.surface_get_arrays(0)
	var n:=shape.surface_get_array_len(0)
	var count:=n
	var sets:Dictionary={}
	var base:=0
	var limit:=mini(3,levels.size()/2)
	var partitions:=PackedInt32Array()
	for step in levels.size()/2:
		var data:PackedByteArray=levels[2*step+1]
		var indices:PackedInt32Array
		if n>65536:
			indices=data.to_int32_array()
		else:
			indices.resize(data.size()/2)
			for j in indices.size():indices[j]=data.decode_u16(j*2)
		if step<limit:
			# Some exporters keep a few high numbered indices. Use the
			# actual largest one, including any needed by a shared tail.
			var final:=0
			for i in indices:final=maxi(final,i)
			if step+1==limit and levels.size()>2*limit:final=n-1
			if final>=n:return shape
			base=count
			partitions.append(base)
			for channel in Mesh.ARRAY_INDEX:
				if streams[channel]==null:continue
				var stride:=4 if channel==Mesh.ARRAY_TANGENT else 1
				if streams[channel].size()!=count*stride:return shape
				streams[channel].append_array(streams[channel].slice(0,(final+1)*stride))
			count+=final+1
		for j in indices.size():indices[j]+=base
		sets[levels[2*step]]=indices
	var shape2:=ArrayMesh.new()
	shape2.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,streams,[],sets,int(src.format)&Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	shape2.custom_aabb=shape.custom_aabb
	shape2.resource_name=shape.resource_name
	shape2.surface_set_material(0,shape.surface_get_material(0))
	shape2.set_meta("partitions",partitions)
	return shape2


# Forms in these collections use non-overlapping vertex ranges. Godot
# selects a short paired index buffer around each screen-size boundary.
# No node switching, no new materials per cell and no per-frame mesh work.
const FORMS := [
	"Acacia","Bush","Canopy","Ferns","HighAlbizia","HighKapok","Kapok","Palm","RainTree","Raincrown",
	"Banana","Calathea","Sisal","Bromeliad","RockLily","Liana","BracketFungus","Loam","Buttress",
	"Strangler","WingRoot","ForkRoot","LoopRoot","RootArch","FigArch","FigGarden",
	"SpruceB","OrchidSpray","Orchid","Starvine","Trumpet","SolarLily","CometLily","NileAgave",
	"LightMast","Marina","Moraine","Sawmill","Lumber","SawMotor","Ripsaw","LogRollers","Terminal","Lotus",
	"HeatExchanger","PortalIntake","VortexCap","ReefPlinth","ChimneySponge","Serac","BasaltOrgan"
]


static func range_start(data: PackedByteArray,wide: bool) -> int:
	if wide:
		var words:=data.to_int32_array()
		words.sort()
		return words[0]
	var result:=65535
	for j in range(0,data.size(),2):
		result=mini(result,data.decode_u16(j))
	return result


static func pair_forms(shape: Mesh,kind: String,scanned:=false) -> Mesh:
	var shared:=kind in SHARED and not scanned
	if not scanned and kind not in FORMS and not shared:return shape
	if not shape is ArrayMesh or shape.has_meta("overlap"):return shape
	if shared:shape=separate_forms(shape as ArrayMesh)
	var surfaces:Array=shape.get("_surfaces")
	if surfaces.size()!=1 or not surfaces[0].has("lods"):return shape
	var layer:Dictionary=surfaces[0]
	var levels:Array=layer.lods
	var bank:bool=scanned and levels.size()==2 and shape.get_meta("specimen").slot=="bank"
	if levels.size() not in [4,6] and not bank and not shape.has_meta("partitions"):return shape
	var next:Array=[]
	var fences:=Vector3i(2147483647,2147483647,2147483647)
	var cuts:=Vector3(1.e5,1.e5,1.e5)
	var previous:PackedByteArray=layer.index_data
	var first:=0
	var authored:Array=shape.get_meta("specimen").lods if scanned else []
	for j in levels.size()/2:
		var data:PackedByteArray=levels[2*j+1]
		if j>=3:
			next.append_array([levels[2*j],data])
			continue
		var boundary:int
		if scanned:boundary=first+int(authored[j].vertices)
		elif shape.has_meta("partitions"):boundary=shape.get_meta("partitions")[j]
		else:boundary=range_start(data,layer.vertex_count>65536)
		# The built-in simplifier can share positions across levels. Never
		# treat its references as a hierarchy of independent artist meshes.
		if boundary<=first or boundary>=int(layer.vertex_count):return shape
		first=boundary
		fences[j]=boundary
		cuts[j]=levels[2*j]
		# Two cuts leave room on either side of the middle shelf.
		# Closely spaced industrial meshes still require a solo buffer.
		var opening:=.642 if levels.size()<=4 else .718
		var ending:=1.117 if levels.size()<=4 else 1.045
		assert(next.is_empty() or float(next[-2])<cuts[j]*opening)
		next.append_array([cuts[j]*opening,previous+data,cuts[j]*ending,data])
		previous=data
	layer.lods=next
	var result:=ArrayMesh.new()
	result.set("_surfaces",surfaces)
	result.custom_aabb=shape.custom_aabb
	result.resource_name=shape.resource_name
	for key in shape.get_meta_list(): result.set_meta(key,shape.get_meta(key))
	result.set_meta("overlap",true)
	result.set_meta("form_start",fences)
	result.set_meta("form_cut",cuts)
	return result


static func transitions(batch: MultiMeshInstance3D) -> void:
	var shape:=batch.multimesh.mesh
	if not shape.has_meta("form_cut"):return
	var box:=batch.custom_aabb
	if not box.has_volume():box=batch.multimesh.get_aabb()
	var edges:Vector3=shape.get_meta("form_cut")
	batch.set_instance_shader_parameter(&"form_start",shape.get_meta("form_start"))
	batch.set_instance_shader_parameter(&"leaf_center",box.get_center())
	batch.set_instance_shader_parameter(&"leaf_radius",box.size*.5)
	batch.set_instance_shader_parameter(&"leaf_edges",edges*batch.lod_bias)


static func lens(cam: Camera3D) -> Vector4:
	# Use the actual 3D viewport in physical pixels, including in a half
	# or quarter of a split screen. In Godot 4.8 changing the viewport's
	# internal render scale does not move the mesh switch itself.
	var view:=cam.get_viewport()
	var wide:int=(view as Window).size.x if view is Window else (view as SubViewport).size.x
	var gain:=.5*wide*cam.get_camera_projection().x.x/maxf(view.mesh_lod_threshold,.0001)
	var eye:=cam.global_position
	return Vector4(eye.x,eye.y,eye.z,gain)
