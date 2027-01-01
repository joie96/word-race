extends RefCounted
## High alpine islands emerging from the cloud sea. Flight paths and the
## silhouette at all three mesh levels are checked by Art/Tour/skyline.py.
const Layout=preload("res://world/skyline.gd")
const Course=preload("res://race/course.gd")
const Quality=preload("res://core/quality.gd")
const PATH="res://assets/Specimens/"


static func add_to(world:Node3D) -> void:
	var key:String=Course.ALL_KEYS[world.course.track_id]
	if not Layout.PEAKS.has(key):return
	var mesh:=load(PATH+"mountain-peak-summit.res") as ArrayMesh
	var desc:Dictionary=mesh.get_meta("specimen")
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://world/summit.gdshader")
	mat.render_priority=-23
	mat.set_shader_parameter("fields",world.FIELDS)
	mat.set_shader_parameter("reach",Quality.horizon(world.quality))
	mat.set_shader_parameter("ceiling",Layout.PEAKS[key][0][6])
	mat.set_shader_parameter("morning",world.course.id==1)
	if DisplayServer.get_name()!="headless":
		world.surfaces.bind_to(mat,"detail","rock_face_03")
		for slot:String in desc.maps:
			mat.set_shader_parameter(slot,Quality.texture(PATH+desc.maps[slot],world.quality))
	world.shader_list.append(mat)
	for row:Array in Layout.PEAKS[key]:
		var peak:=MeshInstance3D.new()
		peak.name="Summit_"+str(int(row[7]))
		peak.mesh=mesh
		peak.material_override=mat
		peak.transform=Transform3D(Basis(Vector3.UP,row[3]).scaled(Vector3(row[4],row[5],row[4])),Vector3(row[0],row[1],row[2]))
		peak.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		peak.lod_bias=[.83,1.08,1.48][world.far_detail]
		world.add_child(peak)
