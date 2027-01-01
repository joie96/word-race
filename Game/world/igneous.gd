extends RefCounted
## The 17k triangle bowl is shared. Only the aspect, orientation, buried
## rim and flow strength differ. Native mesh LODs handle distant slopes.
const Quality=preload("res://core/quality.gd")
const PATH="res://assets/Specimens/"


static func add_to(world:Node3D,data:PackedFloat32Array,survey:Array) -> void:
	assert(data.size()==survey.size()*12)
	var source:=load(PATH+"Caldera.glb") as PackedScene
	var library:=source.instantiate()
	var model:=library as MeshInstance3D
	if not model:model=library.find_children("*","MeshInstance3D").front()
	var mesh:=model.mesh
	library.free()
	var skin:=ShaderMaterial.new()
	skin.shader=preload("res://world/igneous.gdshader")
	world.bind_relief(skin)
	world.surfaces.bind_to(skin,"cliff","dark_rock_02")
	world.surfaces.volcanic(skin,true)
	if DisplayServer.get_name()!="headless":
		skin.set_shader_parameter("lava_course",Quality.texture(PATH+"Caldera-flows.jpg",world.quality))
	world.shader_list.append(skin)
	for i in survey.size():
		var j:=i*12+9
		var point:=Vector3(data[j],data[j+1],data[j+2])
		var row:Array=survey[i]
		var axis:=Basis(Vector3.UP,float(row[3]))*Basis.from_scale(Vector3(row[0]*row[2],row[1],row[0])/50.)
		var cone:=MeshInstance3D.new()
		cone.name="Caldera_"+str(i)
		cone.mesh=mesh
		cone.material_override=skin
		cone.transform=Transform3D(axis,point)
		var lower:float=(float(row[4])-point.y)/axis.y.y
		cone.custom_aabb=AABB(Vector3(-50.25,lower-1.,-50.25),Vector3(100.5,58.-lower,100.5))
		cone.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (i==0 or world.shadow_tier>=3) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cone.lod_bias=[.83,1.08,1.51][world.far_detail]
		cone.set_instance_shader_parameter("vent",Vector3(row[4],row[5],row[3]))
		world.add_child(cone)
		if i==0:
			var eruption:=preload("res://world/phenomena.gd").new()
			eruption.erupt(world,point+Vector3.UP*(float(row[1])*.855),float(row[5]))
