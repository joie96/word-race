extends RefCounted
## Precomputed exterior of the combined driving, stunt and wall volumes.
## A junction is a single room. Nothing is placed down the diving line.
const Course = preload("res://race/course.gd")
const Quality = preload("res://core/quality.gd")
const GLAZING = preload("res://world/aqueduct.gdshader")
const TRIM := ["f9972b","e96331","ffb741","17dbbb","f7bb40","ea7433","f49d3d","ffc94e","2ecbb4","fd7338"]
var profile: Dictionary
var texture: Texture2D
var chart := Vector4.ZERO
var regions: Array[MeshInstance3D] = []


func build(world: Node3D, c: Course) -> void:
	var key: String = Course.ALL_KEYS[c.track_id]
	var file := FileAccess.open("res://assets/Scenery/Pressure/%s.scape"%key,FileAccess.READ)
	var tag := file.get_buffer(4).get_string_from_ascii()
	assert(tag=="WRH1")
	var count := file.get_32()
	profile = JSON.parse_string(file.get_buffer(count).get_string_from_utf8())
	assert(profile.course==key and profile.profile==c.tour.pressure.runs)
	var shore: Array = profile.tide
	if not shore.is_empty():
		var w := int(shore[0])
		var h := int(shore[1])
		var data := file.get_buffer(2*w*h)
		chart = Vector4(shore[2],shore[3],w*float(shore[4]),h*float(shore[4]))
		texture = ImageTexture.create_from_image(Image.create_from_data(w,h,false,Image.FORMAT_RG8,data))
	for span in c.tour.pressure.runs:
		var road := c.roads[int(span[0])]
		var step := (road.count-1)/road.length
		for i in range(roundi(span[1]*step),roundi(span[2]*step)+1,maxi(1,roundi(13.*step))):
			world.roofs.append(road.frames[i].origin)
	var mat := ShaderMaterial.new()
	mat.shader = GLAZING
	mat.render_priority = -6
	mat.set_shader_parameter("fields",world.FIELDS)
	mat.set_shader_parameter("fracture",world.ICE)
	mat.set_shader_parameter("waterline",float(profile.level))
	mat.set_shader_parameter("sea_grid",world.water_grid())
	mat.set_shader_parameter("trim",Color(TRIM[int(c.tour.number)-1]))
	if DisplayServer.get_name()!="headless":
		mat.set_shader_parameter("skin",Quality.texture("res://assets/Scenery/Detail/PortSkin.png",world.quality))
		mat.set_shader_parameter("profile",Quality.texture("res://assets/Scenery/Detail/PortProfile.png",world.quality))
	world.shader_list.append(mat)
	for batch in profile.batches:
		var size := int(batch[0])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = bytes_to_var(file.get_buffer(8+12*size))
		arrays[Mesh.ARRAY_NORMAL] = bytes_to_var(file.get_buffer(8+12*size))
		arrays[Mesh.ARRAY_TEX_UV] = bytes_to_var(file.get_buffer(8+8*size))
		arrays[Mesh.ARRAY_TEX_UV2] = bytes_to_var(file.get_buffer(8+8*size))
		arrays[Mesh.ARRAY_CUSTOM0] = file.get_buffer(4*size)
		arrays[Mesh.ARRAY_INDEX] = file.get_buffer(int(batch[1])*4).to_int32_array()
		var shell := ArrayMesh.new()
		shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_CUSTOM_RGBA8_UNORM<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		shell.surface_set_material(0,mat)
		var section := MeshInstance3D.new()
		section.mesh = shell
		section.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		regions.append(section)
		world.add_child(section)
	assert(file.get_position()==file.get_length())
	file.close()


func tide(material: ShaderMaterial) -> void:
	if texture:
		material.set_shader_parameter("harbour",chart)
		material.set_shader_parameter("soundings",texture)
