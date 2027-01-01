extends RefCounted
## Removable, purely visual attachments. Render meshes and profiles never
## determine the footprint, the rolling radius or the suspension geometry.
const Designs = preload("res://race/designs.gd")
const Fleet = Designs.Fleet
const Library = preload("res://assets/data/designs/Bodywork.glb")
const Finish = preload("res://race/bodywork.gdshader")
static var parts: Dictionary = {}
var finish := ShaderMaterial.new()
var body_part := MeshInstance3D.new()
var stock: Array[ArrayMesh] = []
var tyres: Array[ArrayMesh] = []
var rims: Array[MeshInstance3D] = []
var originals: Array[Material] = []
var rubber: Array[Material] = []


func _init(body:Node3D,wheels:Node3D,model:int,layers:int,bias:float) -> void:
	if parts.is_empty():
		var meshes := Library.instantiate()
		for o:MeshInstance3D in meshes.find_children("*","MeshInstance3D",true,false):
			parts[String(o.name)]=o.mesh
		meshes.free()
	finish.shader=Finish
	body_part.name="Coachwork"
	body_part.layers=layers
	body_part.lod_bias=bias
	body_part.material_override=finish
	body.add_child(body_part)
	# Preserve the original ArrayMesh and all of its LODs for the first
	# two looks. Strip just the alloy slot from a private copy for kits.
	# Two racers in the same car can therefore have independent castings.
	for wheel:MeshInstance3D in wheels.get_children():
		var source:=wheel.mesh as ArrayMesh
		assert(source.get_surface_count()==2 and source.surface_get_material(0).resource_name=="Rubber")
		stock.append(source)
		rubber.append(wheel.get_surface_override_material(0))
		originals.append(wheel.get_surface_override_material(1))
		var tyre:=source.duplicate() as ArrayMesh
		tyre.shadow_mesh=null
		tyre.surface_remove(1)
		tyres.append(tyre)
		var rim:=MeshInstance3D.new()
		rim.name="Alloy"
		rim.layers=wheel.layers
		rim.lod_bias=bias
		# The wheel's original low-poly sun silhouette still spins with it.
		rim.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rim.material_override=finish
		var radius:float=wheel.get_meta("radius")
		var side:=signf(wheel.position.x)
		var widths:Vector4=Fleet.TYRES[model]
		var width:=widths.z if wheel.position.z<0. else widths.w
		rim.transform=Transform3D(Basis.from_scale(Vector3(side,1.,1.)*radius),Vector3(side*width*.5,0,0))
		wheel.add_child(rim)
		rims.append(rim)


func fit(model:int,slot:int) -> void:
	var active:=Designs.modified(slot)
	body_part.visible=active
	if active:
		body_part.mesh=parts["Kit%02d_%d"%[Fleet.NUMBER[model],slot]]
		finish.set_shader_parameter("lacquer",Designs.primary(model,slot))
		finish.set_shader_parameter("stripe",Designs.accent(model,slot))
	for i in rims.size():
		var rim:=rims[i]
		var wheel:=rim.get_parent() as MeshInstance3D
		rim.visible=active
		if active:
			rim.mesh=parts["Insert%d"%Designs.Hardware.INSERTS[model][slot-Designs.FIRST_KIT]]
		var replace:=tyres[i] if active else stock[i]
		if wheel.mesh!=replace:
			if active:wheel.set_surface_override_material(1,null)
			wheel.mesh=replace
			wheel.set_surface_override_material(0,rubber[i])
			if not active:wheel.set_surface_override_material(1,originals[i])
