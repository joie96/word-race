extends SceneTree
const Camera = preload("res://race/chase.gd")
const Vehicle = preload("res://race/vehicle.gd")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var misses := 0
	for m in Vehicle.NAMES.size():
		var rig := Vehicle.new()
		root.add_child(rig)
		rig.build(m,-1,true)
		var upper := PackedFloat32Array([0.,0.,0.,0.,0.])
		for part in rig.body.find_children("*","MeshInstance3D",true,false):
			var mesh := part as MeshInstance3D
			var xform := mesh.global_transform
			for i in mesh.mesh.get_surface_count():
				var verts: PackedVector3Array = mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
				for v in verts:
					var p := xform*v
					if p.z>-.72 or absf(p.x)>1.: continue
					for j in 5:
						if p.z < -.72-.27*j and p.y>upper[j]: upper[j]=p.y
		var vals: Array = []
		for val in upper: vals.append(snappedf(val,.01))
		var clearance: float = Camera.COCKPIT[m]-upper[0]
		print(m," ",Vehicle.NAMES[m]," ",vals," free space ",snappedf(clearance,.001))
		if clearance<.145:
			misses += 1
			push_error(Vehicle.NAMES[m]+" hood camera obstruction")
		rig.free()
	print("Bonnet mounts ",Vehicle.NAMES.size()," issues ",misses)
	quit(1 if misses else 0)
