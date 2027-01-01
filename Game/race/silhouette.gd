extends RefCounted
## Only the light sees these meshes. Sunlight uses five draws per car
## per cascade even when the visible car has many different coatings.
const LIBRARY = preload("res://assets/Scenery/Detail/Shadows.glb")
const ONLY := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
static var shapes := {}


static func attach(body: Node3D,wheels: Node3D,key: String,layers: int,bias: float) -> void:
	if shapes.is_empty():
		var models := LIBRARY.instantiate()
		for part: MeshInstance3D in models.find_children("*","MeshInstance3D",true,false):
			shapes[String(part.name)]=part.mesh
		models.free()
	var sockets := {key+"Chassis":body}
	for tire: Node3D in wheels.get_children():
		sockets[key+String(tire.name)]=tire
	for name: String in sockets:
		if not shapes.has(name):
			push_error("Missing car shadow for "+name)
			return
	for obj: MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
		obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for name: String in sockets:
		var cast := MeshInstance3D.new()
		cast.mesh=shapes[name]
		cast.name="Sun outline"
		cast.layers=layers
		cast.lod_bias=bias
		cast.cast_shadow=ONLY
		sockets[name].add_child(cast)
