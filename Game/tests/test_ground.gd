extends SceneTree
const Profile = preload("res://core/profile.gd")
## Verify the actual drawing grid on full detail and coarse split-screen meshes.
const Landscape = preload("res://world/landscape.gd")
const Course = preload("res://race/course.gd")
var indices := PackedInt32Array()
var corners := PackedVector3Array()
var failures := 0
var checks := 0
var trees := 0


# RenderingServer's dummy driver returns identity for every MultiMesh transform.
# Validate the submitted transforms too, including in non-graphical CI runs.
class Survey extends Landscape:
	var submitted := {}
	var gpu_errors := 0

	func make_batch(kind: String, shape: Mesh, parts: Array, sockets := PackedColorArray()) -> MultiMesh:
		var result := super.make_batch(kind,shape,parts,sockets)
		if kind not in FOLIAGE and kind not in ["Fir","Strangler","Planter","BeaconA","Lifeboat"]: return result
		if not submitted.has(kind): submitted[kind] = []
		submitted[kind].append_array(parts)
		if DisplayServer.get_name()!="headless":
			for j in parts.size():
				if not result.get_instance_transform(j).is_equal_approx(parts[j]): gpu_errors += 1
		return result


func _initialize() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	var data := plane.get_mesh_arrays()
	indices = data[Mesh.ARRAY_INDEX]
	corners = data[Mesh.ARRAY_VERTEX]
	run.call_deferred()


func expect(test: bool, label: String) -> void:
	checks += 1
	if not test:
		failures += 1
		if failures<=10: push_error(label)


func compare(land: Landscape, p: Vector3) -> float:
	var step := land.terrain_step*land.stride
	var cell := ((Vector2(p.x,p.z)-land.terrain_edge)/step).floor()
	var cell_min := land.terrain_edge+cell*step
	var points := PackedVector3Array()
	for corner in corners:
		var offset := Vector2(corner.x,corner.z)+Vector2(.5,.5)
		var grid := Vector2i(cell+offset)*land.stride
		if mini(grid.x,grid.y)<0 or maxi(grid.x,grid.y)>=land.tile_count: return -INF
		var h := land.heights[grid.y*land.tile_count+grid.x]
		points.append(Vector3(cell_min.x+offset.x*step,h,cell_min.y+offset.y*step))
	for i in [0,3]:
		var crossing: Variant = Geometry3D.segment_intersects_triangle(p+Vector3.UP*999.,p+Vector3.DOWN*999.,
				points[indices[i]],points[indices[i+1]],points[indices[i+2]])
		if crossing!=null: return (crossing as Vector3).y
	# Ray precisely on a tile edge.
	return land.ground_at(p)


func swell(p: Vector2,time: float) -> float:
	var slow := sin(p.dot(Vector2(.019,.028))+time*.13)
	var broad := cos(p.dot(Vector2(.005,-.014))-time*.29)
	var h := sin(p.dot(Vector2(.051,.028))+time*.71+2.6*broad+.9*slow)
	h+=.57*cos(p.dot(Vector2(.061,-.053))-time*.43+slow*3.2)
	return .77*(h*.623+slow*.32)*(1.-.29*absf(broad))


func sea_plane(land: Survey,id: int) -> void:
	var grid := land.water_grid()
	var start := Vector2(grid.x,grid.y)
	var plane: PlaneMesh
	var y := 0.
	var wet := {}
	for item in land.get_children():
		if item is MeshInstance3D and item.mesh is PlaneMesh:
			var shape := item.mesh as PlaneMesh
			if shape.material is ShaderMaterial and shape.material.shader==Landscape.LIQUID:
				plane=shape
				var ref: Vector2 = Vector2(item.position.x,item.position.z)-plane.size*.5
				y=item.position.y
				expect(start.distance_to(ref)<.001 and is_equal_approx(plane.size.x/(plane.subdivide_width+1),grid.z),"Water mesh size")
		if item is MultiMeshInstance3D and (item.name.begins_with("BeaconA") or item.name.begins_with("Lifeboat")):
			var coat := item.material_override as ShaderMaterial
			expect(coat.get_shader_parameter("sea_grid")==grid,"Mooring follows the actual sea grid")
			wet[coat]=true
	expect(plane!=null and wet.size()==2,"Water and both shared finishes")
	var marks: Array=land.submitted.get("BeaconA",[])
	var craft: Array=land.submitted.get("Lifeboat",[])
	expect(marks.size()==(106 if id==7 else 142) and land.buoy_anchors.is_empty(),"Shared buoys")
	expect(craft.size()==(20 if id==7 else 25),"Launch count")
	for pose: Transform3D in marks+craft:
		expect(absf(pose.origin.y-y)<.21 and pose.basis.y.normalized().dot(Vector3.UP)>.999,"Anchor at sea level")
		var p := Vector2(pose.origin.x,pose.origin.z)
		var cell := (p-start)/grid.z
		var base := start+cell.floor()*grid.z
		var uv := cell-cell.floor()
		for t: float in [0.,1.43,4.27,8.91,18.3,36.8]:
			var points:=PackedVector3Array()
			for q in corners:
				var pos := base+Vector2(q.x+.5,q.z+.5)*grid.z
				points.append(Vector3(pos.x,swell(pos,t),pos.y))
			var hit := INF
			for i in [0,3]:
				var crossing: Variant=Geometry3D.segment_intersects_triangle(Vector3(p.x,4.,p.y),Vector3(p.x,-4.,p.y),
						points[indices[i]],points[indices[i+1]],points[indices[i+2]])
				if crossing!=null:
					hit=(crossing as Vector3).y
					break
			var inv := uv.x+uv.y>1.
			var first := base+Vector2.ONE*grid.z if inv else base
			var fraction := Vector2.ONE-uv if inv else uv
			var edge := -grid.z if inv else grid.z
			var level := swell(first,t)
			var dx := swell(first+Vector2(edge,0.),t)-level
			var dz := swell(first+Vector2(0.,edge),t)-level
			level+=fraction.dot(Vector2(dx,dz))
			expect(absf(hit-level)<.0002,"Mooring at %s moves through the sea surface at %s s"%[p,t])


func run() -> void:
	for id in Course.NAMES.size():
		if id in [1,2,3,4]: continue
		var course := Course.new(id)
		for layout: Vector2i in [Vector2i(2,1),Vector2i(2,4),Vector2i(0,4)]:
			var count := layout.y
			var land := Survey.new()
			root.add_child(land)
			land.build(course,layout.x,count)
			if id in [7,12]: sea_plane(land,id)
			expect(land.stride==(2 if layout.x==0 else 1),"Terrain grid on "+Course.KEYS[id])
			var min_depth := 2000.
			expect(land.gpu_errors==0,"GPU transform differs from planting coordinates")
			for kind: String in land.submitted:
				if kind not in Landscape.FOLIAGE and kind!="Fir": continue
				for tr: Transform3D in land.submitted[kind]:
					var root_p := tr.origin
					if kind in ["Ferns","Raincrown"]:
						# Hanging ferns use the same mesh as ground shrubs. Check
						# them against their actual support on the raised deck.
						var hanging := kind=="Ferns"
						var nearest := INF
						for support: Transform3D in land.submitted.get("Planter" if hanging else "Strangler",[]):
							var tip := support.origin
							if hanging: tip += support.basis.y.normalized()*2.04
							nearest = minf(nearest,tip.distance_to(root_p))
						expect(nearest<.03, "%s support %.2f m away on %s at %s"%[kind,nearest,Course.KEYS[id],root_p])
						trees += 1
						continue
					var surface := compare(land,root_p)
					if not is_finite(surface): continue
					trees += 1
					expect(absf(surface-land.ground_at(root_p))<.003,"Height mismatch "+str(root_p))
					expect(surface>=root_p.y,"Unsupported tree "+str(root_p))
			for road in course.roads:
				for i in road.frames.size():
					var frame := road.frames[i]
					var lane := road.width(road.length*float(i)/(road.frames.size()-1))
					for side in [-lane,0.,lane]:
						var p: Vector3 = frame*Vector3(side,0.,0.)
						min_depth = minf(min_depth,p.y-land.ground_at(p))
			expect(min_depth>1.,"Terrain intersects road "+Course.NAMES[id])
			print(Course.KEYS[id]," x",count," stride ",land.stride," gap %.1f m"%min_depth)
			land.free()
			await process_frame
	expect(trees>10000,"Expected plants on all terrain meshes")
	print(trees," placements, ",checks," ground checks, ",failures," failures")
	await Profile.close_game(self,1 if failures>0 else 0)
