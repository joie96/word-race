extends RefCounted
## High cloud streets. A single volume can span a launch, two parallel arcs
## of different lengths and their landing. The axis is independent of the
## road roll, so the storm does not turn with the car during an inversion.
const Roads = preload("res://world/road_mesh.gd")
const CUMULUS = preload("res://world/cloud.gdshader")
const DISCHARGE = preload("res://world/sheet_lightning.gdshader")
const Field = preload("res://world/storm_field.gd")
const Quality = preload("res://core/quality.gd")


static func build(root: Node3D, materials: Array[ShaderMaterial],
		rows: Array, level: int, views: int) -> void:
	var samples := 23 if level==2 and views==1 else (15 if level>0 and views<=2 else 11)
	var mip := maxi(0,3-Quality.option("textures",level))
	for passage: Array in rows:
		var sector:int=passage[4]
		var n:int=passage[5]
		var extent := Field.box(Roads.STORMS[sector][n])
		var field := Field.load_level(sector,n,extent,mip)
		if not field:
			push_error("Missing or incomplete storm "+Field.path(sector,n))
			continue
		# Use the full source volume with the surveyed longitudinal scale.
		extent=Field.box(passage)
		formation(root,materials,field,samples,passage[0],passage[1],passage[2],passage[3],sector==1,extent)


static func formation(root: Node3D, materials: Array[ShaderMaterial], density: Texture3D,
		samples: int, entry: Vector3, exit: Vector3, gallery: Vector2, strikes: Array, morning: bool, extent: Vector3) -> void:
	var axis := entry.direction_to(exit)
	var right := Vector3.UP.cross(axis).normalized()
	var basis := Basis(right,axis.cross(right),axis)
	var length := entry.distance_to(exit)
	var mat := ShaderMaterial.new()
	mat.shader = CUMULUS
	mat.set_shader_parameter("atmosphere",density)
	mat.set_shader_parameter("morning",morning)
	mat.set_shader_parameter("extent",extent)
	mat.set_shader_parameter("clearance",gallery)
	mat.set_shader_parameter("steps",samples)
	mat.set_shader_parameter("electric",not strikes.is_empty())
	mat.render_priority = -14
	materials.append(mat)
	var box := BoxMesh.new()
	box.size = extent*2.
	box.material = mat
	var formation_mesh := MeshInstance3D.new()
	formation_mesh.name = "Storm"
	formation_mesh.mesh = box
	formation_mesh.transform = Transform3D(basis,(entry+exit)*.5)
	formation_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(formation_mesh)
	if strikes.is_empty(): return
	# Angular, branching discharges on the inside of the cloud. Never cross
	# either flight path, even at their different apices.
	var seedgen := RandomNumberGenerator.new()
	seedgen.seed = 12371 if morning else 5917
	var arc := Roads.Buffer.new()
	for i in strikes.size():
		var age := float(strikes[i])
		var radius_here := lerpf(gallery.x,gallery.y,age/length)-2.4
		var sense := -1. if i%2==0 else 1.
		var a := seedgen.randf_range(.046,.58)
		var b := seedgen.randf_range(1.48,2.1)
		var n := 34
		var pts := PackedVector3Array()
		for j in n+1:
			var u := float(j)/n
			var spin := lerpf(a,b,u)+seedgen.randf_range(-.023,.023)
			var jitter := seedgen.randf_range(-2.2,2.2)+sin(18.61*u)*1.84+2.17*cos(8.7*u+i)
			var r := radius_here+seedgen.randf_range(-.9,.9)
			var p := Vector3(sense*sin(spin)*r,cos(spin)*r,age+jitter)
			pts.append(p)
		var start := fmod(float(i)*.27,1.)
		bolt(arc,pts,start,.94)
		for j in [7,15,20]:
			var q := pts[j]
			var branch := PackedVector3Array([q])
			var step := Vector3(.38*sense,-1.07,1.31 if j==15 else -1.31)
			for k in 9:
				q+=step+Vector3(seedgen.randf_range(-.6,.6),seedgen.randf_range(-.41,.4),seedgen.randf_range(-1.,1.))
				branch.append(q)
			bolt(arc,branch,start,.36)
	var lightning := ShaderMaterial.new()
	lightning.shader = DISCHARGE
	lightning.render_priority = -12
	materials.append(lightning)
	var geometry := ArrayMesh.new()
	arc.apply(geometry,lightning)
	var emitter := MeshInstance3D.new()
	emitter.name = "Lightning"
	emitter.mesh = geometry
	emitter.transform = Transform3D(basis,entry)
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(emitter)


static func bolt(arc: Roads.Buffer, points: PackedVector3Array, phase: float, width: float) -> void:
	var offset := arc.v.size()
	for j in points.size():
		var t := float(j)/(points.size()-1.)
		var p := points[j]
		var side := Vector3.BACK*width*(1.72-.93*t)
		var normal := -Vector3(p.x,p.y,0.).normalized()
		for m in [-1,1]:
			arc.point(p+side*m,normal,Vector3.BACK,Vector2(m,t),Vector2(phase,width),Color.WHITE)
	arc.strip(offset,2,points.size())
