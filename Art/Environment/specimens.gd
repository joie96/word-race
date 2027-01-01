extends SceneTree
## Convert the verified CC0 meshes to native resources. The only external
## inputs are the intermediate buffers written by specimens.mjs or seabed.py.
const DEST := "res://assets/Specimens/"
var folder: String


func _initialize() -> void:
	var work := OS.get_environment("WR_KIT")
	if work.is_empty(): work=ProjectSettings.globalize_path("res://../Build/Work26/FieldTrip")
	folder=work.path_join("assemblies")
	var todo: Array = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("parts.json")))
	if todo.is_empty():
		push_error("Missing or empty parts list")
		quit(1)
		return
	for key: String in todo:
		if not store(key):
			push_error("Cannot bake "+key)
			quit(1)
			return
	print("Baked ",todo.size()," native mesh surfaces.")
	quit()


func store(key: String) -> bool:
	var file := FileAccess.open(folder.path_join(key+".wrp"),FileAccess.READ)
	if not file or file.get_buffer(4).get_string_from_ascii()!="WRP1": return false
	var info: Dictionary = JSON.parse_string(file.get_buffer(file.get_32()).get_string_from_utf8())
	if info.key!=key or info.lods.size() not in [2,3]: return false
	var positions := PackedVector3Array()
	var normal := PackedVector3Array()
	var tangent := PackedFloat32Array()
	var uv := PackedVector2Array()
	var weights := PackedVector2Array()
	var colour := PackedColorArray()
	var main := PackedInt32Array()
	var lods := {}
	var first := 0
	var depth := 0.
	for level: Dictionary in info.lods:
		var count := int(level.vertices)
		if count<=0 or int(level.indices)%3!=0 or int(level.indices)<=0: return false
		positions.append_array(file.get_buffer(count*12).to_vector3_array())
		normal.append_array(file.get_buffer(count*12).to_vector3_array())
		tangent.append_array(file.get_buffer(count*16).to_float32_array())
		uv.append_array(file.get_buffer(count*8).to_vector2_array())
		weights.append_array(file.get_buffer(count*8).to_vector2_array())
		var tint := file.get_buffer(count*4)
		colour.resize(first+count)
		for j in count:
			var k := j*4
			colour[first+j]=Color8(tint[k],tint[k+1],tint[k+2],tint[k+3])
		var indices := file.get_buffer(int(level.indices)*4).to_int32_array()
		for value in indices:
			if value<first or value>=first+count: return false
		if first==0:
			main=indices
		else:
			if level.cut<=depth or indices.size()>=main.size(): return false
			depth=level.cut
			lods[depth]=indices
		first+=count
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=positions
	arrays[Mesh.ARRAY_NORMAL]=normal
	arrays[Mesh.ARRAY_TANGENT]=tangent
	arrays[Mesh.ARRAY_COLOR]=colour
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_TEX_UV2]=weights
	arrays[Mesh.ARRAY_INDEX]=main
	var mesh := ArrayMesh.new()
	mesh.resource_name=key
	var b: Array = info.bounds
	var lower := Vector3(b[0],b[1],b[2])
	mesh.custom_aabb=AABB(lower,Vector3(b[3],b[4],b[5])-lower)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods,Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	if mesh.get_surface_count()!=1 or mesh.surface_get_array_len(0)!=first: return false
	if info.has("animation"):
		var w := int(info.animation.width)
		var h := int(info.animation.height)
		var sheet := Image.create_from_data(w,h,false,Image.FORMAT_RGBAH,file.get_buffer(w*h*8))
		if sheet==null or sheet.is_empty(): return false
		mesh.set_meta("motion_sheet",sheet)
	if file.get_position()!=file.get_length(): return false
	file.close()
	mesh.set_meta("specimen",info)
	var target := DEST+key+".res"
	if ResourceSaver.save(mesh,target,ResourceSaver.FLAG_COMPRESS)!=OK: return false
	var copy := ResourceLoader.load(target,"ArrayMesh",ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
	if not copy or not copy.has_meta("specimen") or copy.surface_get_array_len(0)!=first: return false
	if copy.custom_aabb!=mesh.custom_aabb: return false
	if info.has("animation"):
		var stamp := copy.get_meta("motion_sheet") as Image
		if not stamp or stamp.get_format()!=Image.FORMAT_RGBAH: return false
	if info.has("animation") or info.slot=="hull":
		var baked: PackedVector2Array = copy.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
		for i in first:
			if baked[i].round()!=weights[i]: return false
	print(key," vertices ",first," triangles ",main.size()/3," + ",lods.size()," LODs")
	return true
