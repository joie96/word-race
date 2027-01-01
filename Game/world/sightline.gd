extends RefCounted
## Only the scenery cells touched by a camera boom need the masked
## material. Other cells keep their normal early depth test. World-space
## bounds are indexed once, independently of the course or chosen branch.
const STATION = preload("res://world/station.gdshader")
const BEDROCK = preload("res://world/outcrop.gdshader")
const STATION_NEAR = preload("res://world/station_near.gdshader")
const BEDROCK_NEAR = preload("res://world/outcrop_near.gdshader")
const DETAIL = preload("res://world/detail.gdshader")
const DETAIL_NEAR = preload("res://world/detail_near.gdshader")
const BLOSSOM = preload("res://world/blossom.gdshader")
const BLOSSOM_NEAR = preload("res://world/blossom_near.gdshader")
const LEAVES = preload("res://world/leaves.gdshader")
const LEAVES_NEAR = preload("res://world/leaves_near.gdshader")
const GROVE = preload("res://world/grove.gdshader")
const GROVE_NEAR = preload("res://world/grove_near.gdshader")
const PAPYRUS = preload("res://world/papyrus.gdshader")
const PAPYRUS_NEAR = preload("res://world/papyrus_near.gdshader")
const KARST = preload("res://world/karst.gdshader")
const KARST_NEAR = preload("res://world/karst_near.gdshader")
const MILL = preload("res://world/mill.gdshader")
const MILL_NEAR = preload("res://world/mill_near.gdshader")
const TERMINAL = preload("res://world/terminal.gdshader")
const TERMINAL_NEAR = preload("res://world/terminal_near.gdshader")
const MINERAL = preload("res://world/mineral.gdshader")
const MINERAL_NEAR = preload("res://world/mineral_near.gdshader")
const MINI = preload("res://world/miniature.gdshader")
const MINI_NEAR = preload("res://world/miniature_near.gdshader")
const CELL := 48.
const REACH := 10. # half of the longest boom, including a stunt
const MARGIN := 6. # leaves time for the transition, wind and moving parts

class Group:
	var batch: MultiMeshInstance3D
	var normal: ShaderMaterial
	var masked: ShaderMaterial
	var last := -1

class Part:
	var group: Group
	var box: AABB
	var shell: TriangleMesh
	var inverse: Transform3D

	# A harbour, gantry or arch can enclose an entire road. Test a
	# small bundle through the actual shell before enabling that batch.
	func crosses(eye: Vector3,target: Vector3,axes: Basis) -> bool:
		if box.intersects_segment(eye,target)==null: return false
		if not shell: return true
		var a := inverse*eye
		var b := inverse*target
		if not shell.intersect_segment(a,b).is_empty(): return true
		var dx := inverse.basis*axes.x*1.55
		var dy := inverse.basis*axes.y*1.23
		for shift: Vector3 in [dx,-dx,dy,-dy,dx+dy,dx-dy,dy-dx,-dx-dy]:
			if not shell.intersect_segment(a+shift,b+shift).is_empty(): return true
		return false

var bins := {}
var broad: Array[Part] = []
var active: Array[Group] = []
var variants := {}
var primed := {}
var frame := 0


func register(batch: MultiMeshInstance3D,parts: Array,updates: Array[ShaderMaterial]) -> void:
	var mat := batch.material_override as ShaderMaterial
	if not mat or not mat.shader:return
	if mat.shader not in [STATION,BEDROCK,DETAIL,GROVE,BLOSSOM,MINI,MINERAL,LEAVES,TERMINAL,MILL,KARST,PAPYRUS] and not mat.shader.resource_path.begins_with("res://world/strata/"): return
	if not variants.has(mat):
		var variant := mat.duplicate() as ShaderMaterial
		if mat.shader==STATION: variant.shader = STATION_NEAR
		elif mat.shader==DETAIL: variant.shader = DETAIL_NEAR
		elif mat.shader==GROVE: variant.shader = GROVE_NEAR
		elif mat.shader==LEAVES: variant.shader = LEAVES_NEAR
		elif mat.shader==BLOSSOM: variant.shader = BLOSSOM_NEAR
		elif mat.shader==MINI: variant.shader = MINI_NEAR
		elif mat.shader==MINERAL: variant.shader = MINERAL_NEAR
		elif mat.shader==TERMINAL: variant.shader = TERMINAL_NEAR
		elif mat.shader==MILL: variant.shader = MILL_NEAR
		elif mat.shader==KARST: variant.shader = KARST_NEAR
		elif mat.shader==PAPYRUS: variant.shader = PAPYRUS_NEAR
		else: variant.shader = BEDROCK_NEAR
		variants[mat] = variant
		updates.append(variant)
	var group := Group.new()
	group.batch = batch
	group.normal = mat
	group.masked = variants[mat]
	var mesh := batch.multimesh.mesh
	# Give the renderer an instance of both shader variants while the
	# world is being built. Reuse an actual batch per vertex layout.
	# The masked material is identical when no camera is behind it.
	if DisplayServer.get_name()!="headless":
		var key := [group.masked.shader,mesh.surface_get_format(0),batch.cast_shadow]
		if not primed.has(key):
			primed[key] = true
			group.batch.material_override = group.masked
			active.append(group)
			group.last = 0
	var local := mesh.get_aabb()
	for pose: Transform3D in parts:
		var part := Part.new()
		part.group = group
		part.box = (pose*local).grow(MARGIN)
		# Swaying fronds can cross the camera without their static faces
		# doing so. Use their padded bounds, also for the tallest crowns.
		if mat.shader!=LEAVES and part.box.size.length_squared()>14400.:
			part.shell = batch.multimesh.mesh.generate_triangle_mesh()
			part.inverse = pose.affine_inverse()
		var lower := cell(part.box.position-Vector3.ONE*REACH)
		var upper := cell(part.box.end+Vector3.ONE*REACH)
		# Large landmarks should not occupy thousands of hash entries.
		if (upper.x-lower.x+1)*(upper.y-lower.y+1)>64:
			broad.append(part)
			continue
		for z in range(lower.y,upper.y+1):
			for x in range(lower.x,upper.x+1):
				var key := Vector2i(x,z)
				if not bins.has(key): bins[key]=[]
				bins[key].append(part)


static func cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/CELL),floori(p.z/CELL))


func check(parts: Array,eye: Vector3,target: Vector3,axes: Basis) -> void:
	for part: Part in parts:
		var group := part.group
		if group.last==frame or not part.crosses(eye,target,axes): continue
		if group.last<0:
			active.append(group)
			group.batch.material_override = group.masked
		group.last = frame


func update(cameras: Array) -> void:
	frame += 1
	for camera in cameras:
		var depth: float = camera.car_depth
		if depth<=2.: continue
		var eye: Vector3 = camera.global_position
		var target: Vector3 = camera.global_transform*Vector3(0.,-.159*depth,-depth)
		var key := cell((eye+target)*.5)
		if bins.has(key): check(bins[key],eye,target,camera.global_basis)
		if not broad.is_empty(): check(broad,eye,target,camera.global_basis)
	for i in range(active.size()-1,-1,-1):
		var group := active[i]
		if group.last+4<frame:
			group.batch.material_override = group.normal
			group.last = -1
			active.remove_at(i)
